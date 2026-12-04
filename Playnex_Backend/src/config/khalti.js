
function getKhaltiConfig() {
  const mode = process.env.KHALTI_MODE || "sandbox";

  if (!["sandbox", "production"].includes(mode)) {
    throw new Error("Invalid KHALTI_MODE");
  }

  if (
    process.env.NODE_ENV === "production" &&
    mode !== "production"
  ) {
    throw new Error(
      "Production backend requires production Khalti"
    );
  }

  const secretKey = process.env.KHALTI_SECRET_KEY;
  const publicBaseUrl = process.env.PUBLIC_BASE_URL;

  if (!secretKey || !publicBaseUrl) {
    throw new Error(
      "Missing Khalti configuration"
    );
  }

  const publicUrl = new URL(publicBaseUrl);

  if (
    mode === "production" &&
    publicUrl.protocol !== "https:"
  ) {
    throw new Error(
      "Production return URL must use HTTPS"
    );
  }

  const apiBase =
    mode === "sandbox"
      ? "https://dev.khalti.com/api/v2"
      : "https://khalti.com/api/v2";

  return {
    mode,
    secretKey,
    apiBase,
    publicBaseUrl: publicUrl.origin
  };
}

module.exports = { getKhaltiConfig };
