'use client';

import { useCallback, useEffect, useState, useTransition } from 'react';
import { usePathname, useRouter } from 'next/navigation';
import { leaveWithConfirmation } from './unsavedEdits';

export type ProductId = 'demystifier' | 'codeflux' | 'transformer' | 'business-review' | 'rad';

/** Single source of truth for where each product lives. */
export const PRODUCT_ROUTES: Record<ProductId, string> = {
  demystifier: '/demystifier',
  codeflux: '/demystifier/codeflux',
  transformer: '/demystifier/transformer',
  'business-review': '/demystifier/business-review',
  rad: '/demystifier/rad',
};

function isProductId(value: string): value is ProductId {
  return Object.prototype.hasOwnProperty.call(PRODUCT_ROUTES, value);
}

/**
 * Navigation between products.
 *
 * - Prefetches every other product route once the browser is idle, so a switch
 *   needs no network round trip (page payload + JS chunk are already cached).
 * - Navigates inside a React transition, exposing `pendingProduct` so the UI can
 *   show feedback immediately instead of freezing on the old screen.
 */
export function useProductNavigation() {
  const router = useRouter();
  const pathname = usePathname();
  const [isPending, startTransition] = useTransition();
  const [target, setTarget] = useState<ProductId | null>(null);

  // Warm the router cache for all other products after first paint.
  useEffect(() => {
    const prefetchAll = () => {
      for (const href of Object.values(PRODUCT_ROUTES)) {
        if (href !== pathname) router.prefetch(href);
      }
    };
    if (typeof window.requestIdleCallback === 'function') {
      const id = window.requestIdleCallback(prefetchAll, { timeout: 2000 });
      return () => window.cancelIdleCallback(id);
    }
    const id = window.setTimeout(prefetchAll, 300);
    return () => window.clearTimeout(id);
  }, [router, pathname]);

  const prefetch = useCallback((product: string) => {
    if (isProductId(product)) router.prefetch(PRODUCT_ROUTES[product]);
  }, [router]);

  const navigate = useCallback((product: string) => {
    if (!isProductId(product)) return;
    const href = PRODUCT_ROUTES[product];
    if (href === pathname) return;
    // A page with edits that would be lost (Business Review) asks first
    leaveWithConfirmation(() => {
      setTarget(product);
      startTransition(() => {
        router.push(href);
      });
    });
  }, [router, pathname]);

  return {
    navigate,
    prefetch,
    pendingProduct: isPending ? target : null,
  };
}
