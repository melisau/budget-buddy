import type { Metadata } from "next";
import { redirect as redirectTo } from "next/navigation";
import { AuthPage } from "@/components/auth/auth-page";
import { signedInDestination } from "@/lib/auth/signed-in-destination";
import { getAuthState } from "@/lib/auth/supabase-server";

export const metadata: Metadata = { title: "Create your free account", description: "Start using BudgetBuddy for free: track spending, budgets, savings goals and family finances in Turkish or English.", alternates: { canonical: "/sign-up" } };

export default async function Page({ searchParams }: { searchParams: Promise<{ redirect?: string; error?: string; status?: string }> }) {
	const { redirect, error, status } = await searchParams;
	const destination = redirect === "/family" ? "/family" : "/dashboard";
	// Someone who is already signed in never sees the form, also when Back brings them here.
	const signedIn = signedInDestination(await getAuthState(), destination);
	if (signedIn) redirectTo(signedIn);
	return <AuthPage mode="sign-up" errorCode={error} status={status} redirectTo={destination} />;
}
