"use strict";
Object.defineProperty(exports, "__esModule", { value: true });
exports.bindPesapalSecrets = bindPesapalSecrets;
exports.handlePesapalSubmitOrder = handlePesapalSubmitOrder;
exports.handlePesapalIpn = handlePesapalIpn;
let admin = null;
function getAdmin() {
    if (!admin) {
        admin = require('firebase-admin');
    }
    return admin;
}
let firestore = null;
function getDb() {
    if (!firestore) {
        const a = getAdmin();
        if (!a.apps.length) {
            a.initializeApp();
        }
        firestore = a.firestore();
    }
    return firestore;
}
function ensureAdminAuth() {
    const a = getAdmin();
    if (!a.apps.length)
        a.initializeApp();
}
let pesapalConsumerKey = null;
let pesapalConsumerSecret = null;
function bindPesapalSecrets(key, secret) {
    pesapalConsumerKey = key;
    pesapalConsumerSecret = secret;
}
function requireSecrets() {
    if (!pesapalConsumerKey || !pesapalConsumerSecret) {
        throw new Error('PesaPal secrets not bound (internal error)');
    }
    return { key: pesapalConsumerKey, secret: pesapalConsumerSecret };
}
// -----------------------------
// PesaPal configuration (server side)
// -----------------------------
const pesapalBaseUrl = 'https://pay.pesapal.com/v3';
const pesapalHostingBaseUrl = 'https://mrms-b7aa6.web.app';
const pesapalCallbackUrl = `${pesapalHostingBaseUrl}/pesapal_callback.html`;
const pesapalCancellationUrl = `${pesapalHostingBaseUrl}/pesapal_callback.html`;
const pesapalIpnUrl = 'https://us-central1-mrms-b7aa6.cloudfunctions.net/pesapalIpn';
function getRequiredEnv(name) {
    const v = process.env[name];
    if (!v || !v.trim()) {
        throw new Error(`Missing required environment variable: ${name}`);
    }
    return v;
}
async function getPesapalToken() {
    const { key, secret } = requireSecrets();
    const consumerKey = key.value() || getRequiredEnv('PESAPAL_CONSUMER_KEY');
    const consumerSecret = secret.value() || getRequiredEnv('PESAPAL_CONSUMER_SECRET');
    console.log('PesaPal credentials length', {
        consumerKeyLength: consumerKey.length,
        consumerSecretLength: consumerSecret.length,
    });
    const url = `${pesapalBaseUrl}/api/Auth/RequestToken`;
    const resp = await fetch(url, {
        method: 'POST',
        headers: {
            Accept: 'application/json',
            'Content-Type': 'application/json',
        },
        body: JSON.stringify({
            consumer_key: consumerKey,
            consumer_secret: consumerSecret,
        }),
    });
    if (!resp.ok) {
        const body = await resp.text();
        throw new Error(`PesaPal auth failed: ${resp.status} ${body}`);
    }
    const data = (await resp.json());
    const token = data.token;
    if (!token) {
        throw new Error(`PesaPal auth failed: token missing (${JSON.stringify(data)})`);
    }
    return token;
}
async function registerIpnIfNeeded() {
    const settingsRef = getDb().collection('settings').doc('pesapal');
    const snap = await settingsRef.get();
    const existing = snap.data();
    const notificationId = existing?.notificationId;
    const storedIpnUrl = existing?.ipnUrl;
    if (notificationId && storedIpnUrl === pesapalIpnUrl) {
        return notificationId;
    }
    const token = await getPesapalToken();
    const url = `${pesapalBaseUrl}/api/URLSetup/RegisterIPN`;
    const resp = await fetch(url, {
        method: 'POST',
        headers: {
            Accept: 'application/json',
            'Content-Type': 'application/json',
            Authorization: `Bearer ${token}`,
        },
        body: JSON.stringify({
            url: pesapalIpnUrl,
            ipn_notification_type: 'GET',
        }),
    });
    if (!resp.ok) {
        const body = await resp.text();
        throw new Error(`PesaPal RegisterIPN failed: ${resp.status} ${body}`);
    }
    const data = (await resp.json());
    const id = data.ipn_id ?? data.notification_id;
    if (!id) {
        throw new Error(`PesaPal RegisterIPN: ipn_id missing (${JSON.stringify(data)})`);
    }
    await settingsRef.set({
        notificationId: id,
        ipnUrl: pesapalIpnUrl,
        updatedAt: getAdmin().firestore.FieldValue.serverTimestamp(),
    }, { merge: true });
    return id;
}
async function submitOrderToPesapal(input) {
    const token = await getPesapalToken();
    const notificationId = await registerIpnIfNeeded();
    const url = `${pesapalBaseUrl}/api/Transactions/SubmitOrderRequest`;
    const billingAddress = {
        email_address: input.email,
        country_code: 'UG',
        line_1: '',
        line_2: '',
        city: '',
        state: '',
        postal_code: '',
        zip_code: '',
        middle_name: '',
    };
    if (input.phoneNumber && input.phoneNumber.trim()) {
        billingAddress['phone_number'] = input.phoneNumber.trim();
    }
    if (input.firstName && input.firstName.trim()) {
        billingAddress['first_name'] = input.firstName.trim();
    }
    if (input.lastName && input.lastName.trim()) {
        billingAddress['last_name'] = input.lastName.trim();
    }
    const description = input.description.length > 100 ? input.description.substring(0, 100) : input.description;
    const body = {
        id: input.id,
        currency: input.currency,
        amount: input.amount,
        description,
        callback_url: pesapalCallbackUrl,
        cancellation_url: pesapalCancellationUrl,
        notification_id: notificationId,
        billing_address: billingAddress,
    };
    const resp = await fetch(url, {
        method: 'POST',
        headers: {
            Accept: 'application/json',
            'Content-Type': 'application/json',
            Authorization: `Bearer ${token}`,
        },
        body: JSON.stringify(body),
    });
    const respText = await resp.text();
    if (!resp.ok) {
        throw new Error(`PesaPal SubmitOrderRequest failed: ${resp.status} ${respText}`);
    }
    const data = JSON.parse(respText);
    const orderTrackingId = data['order_tracking_id'] ?? '';
    const merchantReference = data['merchant_reference'] ?? '';
    const redirectUrl = data['redirect_url'] ?? '';
    if (!orderTrackingId || !redirectUrl) {
        throw new Error(`PesaPal SubmitOrderRequest missing fields: ${respText}`);
    }
    return { orderTrackingId, merchantReference, redirectUrl };
}
async function getTransactionStatus(orderTrackingId) {
    const token = await getPesapalToken();
    const url = `${pesapalBaseUrl}/api/Transactions/GetTransactionStatus?orderTrackingId=${encodeURIComponent(orderTrackingId)}`;
    const resp = await fetch(url, {
        method: 'GET',
        headers: {
            Accept: 'application/json',
            Authorization: `Bearer ${token}`,
        },
    });
    const text = await resp.text();
    if (!resp.ok) {
        throw new Error(`PesaPal GetTransactionStatus failed: ${resp.status} ${text}`);
    }
    const data = JSON.parse(text);
    const paymentStatusDescription = data['payment_status_description'] ??
        data['paymentStatusDescription'] ??
        data['description'] ??
        'UNKNOWN';
    const paymentMethod = data['payment_method'];
    const rawCode = data['status_code'] ?? data['statusCode'];
    let statusCode;
    if (typeof rawCode === 'number' && !Number.isNaN(rawCode)) {
        statusCode = rawCode;
    }
    else if (typeof rawCode === 'string' && rawCode.trim() !== '') {
        const n = Number(rawCode);
        if (!Number.isNaN(n))
            statusCode = n;
    }
    const merchantReference = data['merchant_reference'] ??
        data['merchantReference'];
    return { paymentStatusDescription, paymentMethod, statusCode, merchantReference };
}
function extractBearerToken(req) {
    const auth = req.headers.authorization;
    if (!auth)
        return null;
    if (!auth.startsWith('Bearer '))
        return null;
    return auth.substring('Bearer '.length);
}
async function requireAuth(req) {
    const token = extractBearerToken(req);
    if (!token) {
        throw new Error('Missing Authorization: Bearer <token>');
    }
    ensureAdminAuth();
    return getAdmin().auth().verifyIdToken(token);
}
function normalizeStatusToPaymentStatus(statusDescription, statusCode) {
    if (statusCode === 1)
        return 'paid';
    if (statusCode === 2 || statusCode === 0)
        return 'failed';
    if (statusCode === 3)
        return 'cancelled';
    const s = statusDescription.trim().toUpperCase();
    if (s === 'COMPLETED' || s.includes('COMPLETED'))
        return 'paid';
    if (s === 'FAILED' || s === 'REJECTED' || s.includes('FAILED'))
        return 'failed';
    if (s === 'CANCELLED' ||
        s === 'CANCELED' ||
        s.includes('CANCELLED') ||
        s.includes('REVERSED')) {
        return 'cancelled';
    }
    return 'pending';
}
function coerceStringParam(value) {
    if (typeof value === 'string' && value.trim())
        return value.trim();
    if (Array.isArray(value)) {
        for (const item of value) {
            const s = coerceStringParam(item);
            if (s)
                return s;
        }
    }
    return null;
}
function extractOrderTrackingId(req) {
    const query = req.query ?? {};
    const body = req.body ?? {};
    for (const bag of [query, body]) {
        if (!bag || typeof bag !== 'object')
            continue;
        const record = bag;
        for (const key of Object.keys(record)) {
            if (/order.*tracking.*id/i.test(key)) {
                const s = coerceStringParam(record[key]);
                if (s)
                    return s;
            }
        }
    }
    return null;
}
async function findPaymentRefForPesapalOrder(orderTrackingId, merchantReference) {
    let paymentQuerySnap = await getDb()
        .collection('payments')
        .where('pesapalOrderTrackingId', '==', orderTrackingId)
        .limit(1)
        .get();
    if (paymentQuerySnap.empty && merchantReference?.trim()) {
        paymentQuerySnap = await getDb()
            .collection('payments')
            .where('pesapalMerchantReference', '==', merchantReference.trim())
            .limit(1)
            .get();
    }
    if (paymentQuerySnap.empty)
        return null;
    return paymentQuerySnap.docs[0].ref;
}
async function mergePesapalTxIntoPayment(paymentDocRef, orderTrackingId, tx) {
    const paymentStatus = normalizeStatusToPaymentStatus(tx.paymentStatusDescription, tx.statusCode);
    const updates = {
        status: paymentStatus,
        transactionId: orderTrackingId,
        updatedAt: getAdmin().firestore.FieldValue.serverTimestamp(),
    };
    if (paymentStatus === 'paid') {
        updates['paidDate'] = getAdmin().firestore.FieldValue.serverTimestamp();
    }
    await paymentDocRef.set(updates, { merge: true });
}
async function handlePesapalSubmitOrder(req, res) {
    try {
        if (req.method !== 'POST') {
            res.status(405).send('Method Not Allowed');
            return;
        }
        const body = (req.body ?? {});
        if (body.action === 'syncPaymentStatus') {
            const decoded = await requireAuth(req);
            const paymentId = body.paymentId?.toString();
            if (!paymentId) {
                res.status(400).json({ error: 'paymentId required' });
                return;
            }
            const paymentRef = getDb().collection('payments').doc(paymentId);
            const paymentSnap = await paymentRef.get();
            if (!paymentSnap.exists) {
                res.status(404).json({ error: 'Payment not found' });
                return;
            }
            const payment = paymentSnap.data();
            const tenantId = payment.tenantId?.toString();
            if (!tenantId) {
                res.status(400).json({ error: 'Payment missing tenantId' });
                return;
            }
            const tenantSnap = await getDb().collection('tenants').doc(tenantId).get();
            if (!tenantSnap.exists) {
                res.status(400).json({ error: 'Tenant not found' });
                return;
            }
            const tenant = tenantSnap.data();
            if (tenant.userId?.toString() !== decoded.uid) {
                res.status(403).json({ error: 'Forbidden' });
                return;
            }
            const orderTrackingId = payment.pesapalOrderTrackingId?.toString()?.trim();
            if (!orderTrackingId) {
                res.status(400).json({ error: 'Payment has no PesaPal order yet' });
                return;
            }
            const tx = await getTransactionStatus(orderTrackingId);
            await mergePesapalTxIntoPayment(paymentRef, orderTrackingId, tx);
            const paymentStatus = normalizeStatusToPaymentStatus(tx.paymentStatusDescription, tx.statusCode);
            res.status(200).json({ ok: true, status: paymentStatus });
            return;
        }
        const decoded = await requireAuth(req);
        const paymentId = body.paymentId?.toString();
        const id = body.id?.toString();
        const amount = typeof body.amount === 'number' ? body.amount : Number(body.amount);
        const currency = body.currency?.toString();
        const description = body.description?.toString();
        const email = body.email?.toString();
        const phoneNumber = body.phoneNumber?.toString();
        const firstName = body.firstName?.toString();
        const lastName = body.lastName?.toString();
        if (!paymentId || !id || !currency || !description || !email || !Number.isFinite(amount)) {
            res.status(400).json({ error: 'Invalid request payload' });
            return;
        }
        const paymentRef = getDb().collection('payments').doc(paymentId);
        const paymentSnap = await paymentRef.get();
        if (!paymentSnap.exists) {
            res.status(404).json({ error: 'Payment not found' });
            return;
        }
        const payment = paymentSnap.data();
        const payTenantId = payment.tenantId?.toString();
        if (!payTenantId) {
            res.status(400).json({ error: 'Payment missing tenantId' });
            return;
        }
        const tenantRef = getDb().collection('tenants').doc(payTenantId);
        const tenantSnap = await tenantRef.get();
        if (!tenantSnap.exists) {
            res.status(400).json({ error: 'Tenant not found' });
            return;
        }
        const tenant = tenantSnap.data();
        const tenantUserId = tenant.userId?.toString();
        if (tenantUserId !== decoded.uid) {
            res.status(403).json({ error: 'Forbidden' });
            return;
        }
        const result = await submitOrderToPesapal({
            paymentId,
            id,
            amount,
            currency,
            description,
            email,
            phoneNumber: phoneNumber ?? null,
            firstName: firstName ?? null,
            lastName: lastName ?? null,
        });
        await paymentRef.set({
            pesapalOrderTrackingId: result.orderTrackingId,
            pesapalMerchantReference: result.merchantReference || id,
            updatedAt: getAdmin().firestore.FieldValue.serverTimestamp(),
        }, { merge: true });
        res.status(200).json({
            orderTrackingId: result.orderTrackingId,
            merchantReference: result.merchantReference || id,
            redirectUrl: result.redirectUrl,
        });
    }
    catch (e) {
        console.error(e);
        res.status(500).json({ error: e instanceof Error ? e.message : 'Internal error' });
    }
}
async function handlePesapalIpn(req, res) {
    try {
        const orderTrackingId = extractOrderTrackingId(req);
        if (!orderTrackingId) {
            console.warn('pesapalIpn: missing order tracking id', {
                query: req.query,
                hasBody: !!req.body,
            });
            res.status(400).send('Missing orderTrackingId');
            return;
        }
        const tx = await getTransactionStatus(orderTrackingId);
        const paymentRef = await findPaymentRefForPesapalOrder(orderTrackingId, tx.merchantReference);
        if (!paymentRef) {
            console.warn('pesapalIpn: no payment doc', {
                orderTrackingId,
                merchantReference: tx.merchantReference,
            });
            res.status(200).send('OK');
            return;
        }
        await mergePesapalTxIntoPayment(paymentRef, orderTrackingId, tx);
        res.status(200).send('OK');
    }
    catch (e) {
        console.error(e);
        res.status(200).send('OK');
    }
}
