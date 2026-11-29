import { NextResponse } from "next/server";
import { AccessError, getAcceptedFamilyRole, requireAppUser } from "@/lib/auth/authorization";
import { occasions, parseWishlistColor, parseWishPrice, safeProductUrl } from "@/lib/finance/wishlist";
import { getSupabaseServerClient } from "@/lib/supabase/server";

type Context = { params: Promise<{ wishlistId: string }> };
function fail(error: unknown) {
  if (error instanceof AccessError) return NextResponse.json({ error: error.message }, { status: error.status });
  console.error("[wishlist] request failed", error);
  return NextResponse.json({ error: "Unable to update wishlist." }, { status: 500 });
}
async function contextFor(context: Context) {
  const user = await requireAppUser();
  const { wishlistId } = await context.params;
  const supabase = getSupabaseServerClient();
  const { data: list, error } = await supabase.from("wishlists").select("id, family_group_id, owner_user_id").eq("id", wishlistId).maybeSingle();
  if (error) throw error;
  if (!list) throw new AccessError("Wishlist not found.", 404);
  if (list.family_group_id === null) {
    // Personal list: visible only to its owner.
    if (list.owner_user_id !== user.id) throw new AccessError("Wishlist not found.", 404);
  } else if (!await getAcceptedFamilyRole(user.id, list.family_group_id) || !await getAcceptedFamilyRole(list.owner_user_id, list.family_group_id)) {
    throw new AccessError("Wishlist not found.", 404);
  }
  return { user, list, supabase };
}

export async function PATCH(request: Request, context: Context) {
  try {
    const { user, list, supabase } = await contextFor(context);
    const body = await request.json() as { action?: unknown; itemId?: unknown; name?: unknown; note?: unknown; productUrl?: unknown; surprise?: unknown; color?: unknown; title?: unknown; occasion?: unknown; eventDate?: unknown; price?: unknown; priority?: unknown };
    if (body.action === "add" || body.action === "editItem") {
      if (list.owner_user_id !== user.id) throw new AccessError("Only the list owner can change wishes.");
      const name = typeof body.name === "string" ? body.name.trim() : "";
      const note = typeof body.note === "string" ? body.note.trim() : "";
      const productUrl = safeProductUrl(body.productUrl);
      const price = parseWishPrice(body.price);
      if (!name || name.length > 120 || note.length > 300 || productUrl === undefined || price === undefined) return NextResponse.json({ error: "Check the wish details and URL." }, { status: 400 });
      let priceCurrency: string | null = null;
      if (price !== null) {
        const owner = await supabase.from("users").select("currency").eq("id", user.id).single();
        if (owner.error) throw owner.error;
        priceCurrency = owner.data.currency;
      }
      const wish = {
        name, note, product_url: productUrl,
        // Only sent when used or when editing, so adding plain wishes works before migration 0035.
        ...(price !== null || body.action === "editItem" ? { price, price_currency: priceCurrency } : {}),
        ...(body.priority === true || body.action === "editItem" ? { is_priority: body.priority === true } : {}),
      };
      if (body.action === "add") {
        const { error } = await supabase.from("wishlist_items").insert({ wishlist_id: list.id, ...wish });
        if (error) throw error;
        return NextResponse.json({ ok: true });
      }
      if (typeof body.itemId !== "string") return NextResponse.json({ error: "Invalid wish." }, { status: 400 });
      const { data, error } = await supabase.from("wishlist_items").update(wish).eq("id", body.itemId).eq("wishlist_id", list.id).select("id").maybeSingle();
      if (error) throw error;
      if (!data) throw new AccessError("Wish not found.", 404);
      return NextResponse.json({ ok: true });
    }
    if (body.action === "edit") {
      if (list.owner_user_id !== user.id) throw new AccessError("Only the list owner can edit the list.");
      const title = typeof body.title === "string" ? body.title.trim() : "";
      const eventDate = body.eventDate === "" || body.eventDate === null || body.eventDate === undefined ? null : body.eventDate;
      if (title.length < 2 || title.length > 100 || !occasions.includes(body.occasion as typeof occasions[number])) return NextResponse.json({ error: "Check the wishlist fields." }, { status: 400 });
      if (eventDate !== null && (typeof eventDate !== "string" || !/^\d{4}-\d{2}-\d{2}$/.test(eventDate))) return NextResponse.json({ error: "Invalid occasion date." }, { status: 400 });
      const { error } = await supabase.from("wishlists").update({ title, occasion: body.occasion, event_date: eventDate }).eq("id", list.id).eq("owner_user_id", user.id);
      if (error) throw error;
      return NextResponse.json({ ok: true });
    }
    if (body.action === "color") {
      if (list.owner_user_id !== user.id) throw new AccessError("Only the list owner can change the color.");
      const color = parseWishlistColor(body.color);
      if (color === undefined) return NextResponse.json({ error: "Invalid color." }, { status: 400 });
      const { error } = await supabase.from("wishlists").update({ color }).eq("id", list.id).eq("owner_user_id", user.id);
      if (error) throw error;
      return NextResponse.json({ color });
    }
    if (body.action === "settings") {
      if (list.owner_user_id !== user.id) throw new AccessError("Only the list owner can change surprise mode.");
      if (typeof body.surprise !== "boolean") return NextResponse.json({ error: "Invalid surprise setting." }, { status: 400 });
      const { error } = await supabase.from("wishlists").update({ surprise: body.surprise }).eq("id", list.id).eq("owner_user_id", user.id);
      if (error) throw error;
      return NextResponse.json({ surprise: body.surprise });
    }
    if (list.owner_user_id === user.id) throw new AccessError("The list owner cannot reserve their own gifts.");
    if (typeof body.itemId !== "string") return NextResponse.json({ error: "Invalid wish." }, { status: 400 });
    if (body.action === "reserve") {
      // Conditional update is atomic: only one member can reserve a gift.
      const { data, error } = await supabase.from("wishlist_items").update({ reserved_by_user_id: user.id, reserved_at: new Date().toISOString() })
        .eq("id", body.itemId).eq("wishlist_id", list.id).is("reserved_by_user_id", null).select("id").maybeSingle();
      if (error) throw error;
      if (!data) return NextResponse.json({ error: "This gift has already been chosen." }, { status: 409 });
      return NextResponse.json({ ok: true });
    }
    if (body.action === "release") {
      const { data, error } = await supabase.from("wishlist_items").update({ reserved_by_user_id: null, reserved_at: null })
        .eq("id", body.itemId).eq("wishlist_id", list.id).eq("reserved_by_user_id", user.id).select("id").maybeSingle();
      if (error) throw error;
      if (!data) throw new AccessError("Only the person who chose this gift can release it.");
      return NextResponse.json({ ok: true });
    }
    return NextResponse.json({ error: "Unknown action." }, { status: 400 });
  } catch (error) { return fail(error); }
}

export async function DELETE(request: Request, context: Context) {
  try {
    const { user, list, supabase } = await contextFor(context);
    if (list.owner_user_id !== user.id) throw new AccessError("Only the list owner can remove wishes.");
    const body = await request.json() as { itemId?: unknown };
    if (typeof body.itemId === "string") {
      const { error } = await supabase.from("wishlist_items").delete().eq("id", body.itemId).eq("wishlist_id", list.id);
      if (error) throw error;
    } else {
      const { error } = await supabase.from("wishlists").delete().eq("id", list.id).eq("owner_user_id", user.id);
      if (error) throw error;
    }
    return new NextResponse(null, { status: 204 });
  } catch (error) { return fail(error); }
}
