// Sends verification codes with Resend. The key and the sender's address are kept with the hosting company.
const ADDRESS = "https://api.resend.com/emails", LONGEST_WAIT = 10_000;

// Returns nothing if the key or the sender is missing, and the contest then runs without email.
export function resendEmail({ apiKey, from, gameName, send = fetch }) {
  if (!apiKey || !from) return undefined;
  return async ({ to, code }) => {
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
        subject: `Your ${gameName} code is ${code}`,
        text: [
          `Your code is ${code}. Type it into ${gameName} within 15 minutes.`,
          "We only use this address to contact you if you win the weekly contest.",
          "If you didn't ask for a code, you can ignore this email.",
        ].join("\n\n"),
      }),
    });
    // The reply's details stay out of the message, because they could include the address.
    if (!response.ok) throw new Error(`Resend answered ${response.status}`);
  };
}
