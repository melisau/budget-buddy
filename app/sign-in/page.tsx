import type { Metadata } from "next";
import { redirect as redirectTo } from "next/navigation";
import { AuthPage } from "@/components/auth/auth-page";
import { signedInDestination } from "@/lib/auth/signed-in-destination";
import { getAuthState } from "@/lib/auth/supabase-server";

export const metadata: Metadata = { title: "Sign in", robots: { index: false, follow: true } };

export default async function Page({ searchParams }: { searchParams: Promise<{ redirect?: string; error?: string }> }) {
	const { redirect, error } = await searchParams;
	const destination = redirect === "/family" ? "/family" : "/dashboard";
	// Someone who is already signed in never sees the form, also when Back brings them here.
	const signedIn = signedInDestination(await getAuthState(), destination);
	if (signedIn) redirectTo(signedIn);
	return <AuthPage mode="sign-in" errorCode={error} redirectTo={destination} />;
}
