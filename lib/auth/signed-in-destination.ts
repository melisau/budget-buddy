type AuthStateLike = { user: unknown; secondStepPending: boolean };

/**
 * Where a visitor who already has a session goes instead of the sign-in or
 * sign-up form; null means signed out, so the form is shown. Uses the same
 * verified state as the protected layout, so an invalid session is signed out
 * in both places and the two can never redirect to each other in a loop.
 */
export function signedInDestination(state: AuthStateLike, destination: "/dashboard" | "/family"): string | null {
  if (!state.user) return null;
  return state.secondStepPending ? `/auth/two-step?redirect=${encodeURIComponent(destination)}` : destination;
}
