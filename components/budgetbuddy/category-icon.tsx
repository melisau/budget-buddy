import { Bus, Clapperboard, Coins, GraduationCap, Gift, HeartPulse, House, Landmark, Plane, Repeat, Shapes, ShieldCheck, ShoppingBag, ShoppingBasket, Sparkles, UtensilsCrossed, Zap, type LucideIcon } from "lucide-react";

const icons: Record<string, LucideIcon> = {
  Housing: House, Groceries: ShoppingBasket, Dining: UtensilsCrossed, Transport: Bus, Utilities: Zap, Health: HeartPulse,
  Education: GraduationCap, Entertainment: Clapperboard, Shopping: ShoppingBag, Subscriptions: Repeat, "Personal care": Sparkles,
  Travel: Plane, Insurance: ShieldCheck, "Debt payments": Landmark, Gifts: Gift, "Other expenses": Coins,
};

/** The icon of a default expense category; a neutral one for categories the user named. */
export function CategoryIcon({ name }: { name: string }) {
  const Icon = icons[name] ?? Shapes;
  return <Icon aria-hidden="true" />;
}
