// Creates .env with fresh secrets. Refuses to overwrite an existing file:
// new secrets would sign everyone out and lock the app out of its database.
// Usage: node generate-env.mjs <public URL> <site URL> [output file]
import { createSign, generateKeyPairSync, randomBytes, randomUUID } from "node:crypto";
import { writeFileSync } from "node:fs";

const [publicUrl, siteUrl, file = ".env"] = process.argv.slice(2);
for (const url of [publicUrl, siteUrl]) {
  if (!/^https?:\/\/[^/\s]+$/.test(url ?? "")) {
    console.error("usage: node generate-env.mjs https://auth.example.com https://app.example.com [file]");
    process.exit(2);
  }
}

const hex = (bytes) => randomBytes(bytes).toString("hex");
const { privateKey, publicKey } = generateKeyPairSync("ec", { namedCurve: "P-256" });
const kid = randomUUID();
const shared = { kid, use: "sig", alg: "ES256", ext: true };
const jwtKeys = [{ ...privateKey.export({ format: "jwk" }), ...shared, key_ops: ["sign", "verify"] }];
const jwks = { keys: [{ ...publicKey.export({ format: "jwk" }), ...shared, key_ops: ["verify"] }] };

const part = (value) => Buffer.from(JSON.stringify(value)).toString("base64url");
function apiKey(role) {
  const iat = Math.floor(Date.now() / 1000);
  const body = part({ alg: "ES256", typ: "JWT", kid }) + "." + part({ iss: "supabase", role, iat, exp: iat + 10 * 365 * 86400 });
  return body + "." + createSign("SHA256").update(body).sign({ key: privateKey, dsaEncoding: "ieee-p1363" }).toString("base64url");
}

const lines = {
  PUBLIC_URL: publicUrl,
  SITE_URL: siteUrl,
  REDIRECT_URLS: siteUrl + "/auth/callback",
  POSTGRES_PASSWORD: hex(32),
  JWT_SECRET: hex(32),
  JWT_KEYS: "'" + JSON.stringify(jwtKeys) + "'",
  JWT_JWKS: "'" + JSON.stringify(jwks) + "'",
  ANON_KEY: apiKey("anon"),
  SERVICE_ROLE_KEY: apiKey("service_role"),
  S3_ACCESS_KEY_ID: hex(16),
  S3_SECRET_ACCESS_KEY: hex(32),
  GOOGLE_ENABLED: "false",
  GOOGLE_CLIENT_ID: "",
  GOOGLE_CLIENT_SECRET: "",
  SMTP_HOST: "",
  SMTP_PORT: "465",
  SMTP_USER: "",
  SMTP_PASS: "",
  SMTP_FROM: "",
};
writeFileSync(file, Object.entries(lines).map(([k, v]) => k + "=" + v + "\n").join(""), { mode: 0o600, flag: "wx" });
console.log("Wrote " + file + ". Fill in the SMTP and Google values by hand.");
