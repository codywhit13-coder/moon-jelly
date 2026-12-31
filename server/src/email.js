// Sends codes to adults who claim a prize, with Resend. The key and the sender's address are kept with the hosting company.
const ADDRESS = "https://api.resend.com/emails", LONGEST_WAIT = 10_000;

// Returns nothing if the key or the sender is missing, and the contest then runs without email.
export function resendEmail({ apiKey, from, gameName, send = fetch }) {
  if (!apiKey || !from) return undefined;
  return async ({ to, code, nickname, prize }) => {
    const response = await send(ADDRESS, {
      method: "POST",
      signal: AbortSignal.timeout(LONGEST_WAIT),
      headers: {
        Authorization: `Bearer ${apiKey}`,
        "Content-Type": "application/json",
        // Resend refuses requests that do not name the program.
        "User-Agent": "contest-server/1.0",
      },
      body: JSON.stringify({
        from, to: [to],
        subject: `Your ${gameName} prize code is ${code}`,
        text: [
          `${nickname} won ${prize} in the weekly ${gameName} contest. This address was given to us to claim the prize. You need to be 18 or older. If the player is younger, a parent or guardian can claim it for them.`,
          `To claim the prize, type this code into ${gameName} within 15 minutes: ${code}`,
          "We'll then email you a short form to sign, and pay the prize to you. We only use this address for this prize.",
          "If you don't know about this, you can ignore this email.",
        ].join("\n\n"),
      }),
    });
    // The reply's details stay out of the message, because they could include the address.
    if (!response.ok) throw new Error(`Resend answered ${response.status}`);
  };
}
