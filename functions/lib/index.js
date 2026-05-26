"use strict";
var __createBinding = (this && this.__createBinding) || (Object.create ? (function(o, m, k, k2) {
    if (k2 === undefined) k2 = k;
    var desc = Object.getOwnPropertyDescriptor(m, k);
    if (!desc || ("get" in desc ? !m.__esModule : desc.writable || desc.configurable)) {
      desc = { enumerable: true, get: function() { return m[k]; } };
    }
    Object.defineProperty(o, k2, desc);
}) : (function(o, m, k, k2) {
    if (k2 === undefined) k2 = k;
    o[k2] = m[k];
}));
var __setModuleDefault = (this && this.__setModuleDefault) || (Object.create ? (function(o, v) {
    Object.defineProperty(o, "default", { enumerable: true, value: v });
}) : function(o, v) {
    o["default"] = v;
});
var __importStar = (this && this.__importStar) || (function () {
    var ownKeys = function(o) {
        ownKeys = Object.getOwnPropertyNames || function (o) {
            var ar = [];
            for (var k in o) if (Object.prototype.hasOwnProperty.call(o, k)) ar[ar.length] = k;
            return ar;
        };
        return ownKeys(o);
    };
    return function (mod) {
        if (mod && mod.__esModule) return mod;
        var result = {};
        if (mod != null) for (var k = ownKeys(mod), i = 0; i < k.length; i++) if (k[i] !== "default") __createBinding(result, mod, k[i]);
        __setModuleDefault(result, mod);
        return result;
    };
})();
Object.defineProperty(exports, "__esModule", { value: true });
exports.pesapalIpn = exports.pesapalSubmitOrder = void 0;
const https_1 = require("firebase-functions/v2/https");
const params_1 = require("firebase-functions/params");
/**
 * Keep this file tiny: Firebase deploy analyzes/loads the entry module with a ~10s
 * budget. Heavy logic lives in pesapal.impl.ts and is loaded on first request only.
 */
const PESAPAL_CONSUMER_KEY = (0, params_1.defineSecret)('PESAPAL_CONSUMER_KEY');
const PESAPAL_CONSUMER_SECRET = (0, params_1.defineSecret)('PESAPAL_CONSUMER_SECRET');
const pesapalRequestOptions = {
    region: 'us-central1',
    cors: false,
    invoker: 'public',
    secrets: [PESAPAL_CONSUMER_KEY, PESAPAL_CONSUMER_SECRET],
};
let pesapalImplPromise = null;
function loadPesapalImpl() {
    if (!pesapalImplPromise) {
        pesapalImplPromise = Promise.resolve().then(() => __importStar(require('./pesapal.impl'))).then((impl) => {
            impl.bindPesapalSecrets(PESAPAL_CONSUMER_KEY, PESAPAL_CONSUMER_SECRET);
            return impl;
        });
    }
    return pesapalImplPromise;
}
exports.pesapalSubmitOrder = (0, https_1.onRequest)(pesapalRequestOptions, async (req, res) => {
    const impl = await loadPesapalImpl();
    return impl.handlePesapalSubmitOrder(req, res);
});
exports.pesapalIpn = (0, https_1.onRequest)(pesapalRequestOptions, async (req, res) => {
    const impl = await loadPesapalImpl();
    return impl.handlePesapalIpn(req, res);
});
