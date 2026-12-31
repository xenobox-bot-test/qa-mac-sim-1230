const file = "/actions-results/48835bcc/workflow-job-run-133fda40/artifacts/app.zip";
const reasons = {
  timeout: `Request timeout: ${file}`,
  eof: "unexpected end of file",
  retries: "Artifact download failed after 5 retries.",
};
console.log("Preparing to download the following artifacts:");
console.log("- app (ID: 1658704995, Size: 9522)");
console.log(`::error::Unable to download artifact(s): Unable to download and extract artifact: ${reasons[process.env.INPUT_CASE]}`);
process.exitCode = 1;
