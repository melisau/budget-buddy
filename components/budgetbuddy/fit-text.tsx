"use client";

import { useLayoutEffect, useRef, type ReactNode } from "react";

/**
 * One line of text that shrinks to fit its box instead of being cut, like
 * Flutter's FittedBox(scaleDown) in the mobile app. Amounts stay whole.
 */
export function FitText({ children, className }: { children: ReactNode; className?: string }) {
  const ref = useRef<HTMLElement>(null);
  useLayoutEffect(() => {
    const element = ref.current;
    if (!element) return;
    const fit = () => {
      element.style.fontSize = "";
      const { clientWidth, scrollWidth } = element;
      if (clientWidth > 0 && scrollWidth > clientWidth) {
        const size = parseFloat(getComputedStyle(element).fontSize);
        element.style.fontSize = `${Math.max(10, Math.floor((size * clientWidth / scrollWidth) * 10) / 10)}px`;
      }
    };
    fit();
    const observer = new ResizeObserver(fit);
    observer.observe(element);
    return () => observer.disconnect();
  }, [children]);
  return <b ref={ref} className={`fit-text ${className ?? ""}`}>{children}</b>;
}
