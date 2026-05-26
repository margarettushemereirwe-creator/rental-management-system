import { onRequest } from 'firebase-functions/v2/https';
import { defineSecret } from 'firebase-functions/params';
import type { Request, Response } from 'express';

/**
 * Keep this file tiny: Firebase deploy analyzes/loads the entry module with a ~10s
 * budget. Heavy logic lives in pesapal.impl.ts and is loaded on first request only.
 */
const PESAPAL_CONSUMER_KEY = defineSecret('PESAPAL_CONSUMER_KEY');
const PESAPAL_CONSUMER_SECRET = defineSecret('PESAPAL_CONSUMER_SECRET');

const pesapalRequestOptions = {
  region: 'us-central1' as const,
  cors: false,
  invoker: 'public' as const,
  secrets: [PESAPAL_CONSUMER_KEY, PESAPAL_CONSUMER_SECRET],
};

type PesapalImpl = typeof import('./pesapal.impl');

let pesapalImplPromise: Promise<PesapalImpl> | null = null;

function loadPesapalImpl(): Promise<PesapalImpl> {
  if (!pesapalImplPromise) {
    pesapalImplPromise = import('./pesapal.impl').then((impl) => {
      impl.bindPesapalSecrets(PESAPAL_CONSUMER_KEY, PESAPAL_CONSUMER_SECRET);
      return impl;
    });
  }
  return pesapalImplPromise;
}

export const pesapalSubmitOrder = onRequest(pesapalRequestOptions, async (req: Request, res: Response) => {
  const impl = await loadPesapalImpl();
  return impl.handlePesapalSubmitOrder(req, res);
});

export const pesapalIpn = onRequest(pesapalRequestOptions, async (req: Request, res: Response) => {
  const impl = await loadPesapalImpl();
  return impl.handlePesapalIpn(req, res);
});
