// Ingest a remote URL and host it, then wait for it to be playable.
//   npm install "@transcodely/sdk@>=0.3.14"
//
// app_id is REQUIRED on this RPC even with an ak_ key.
import { Transcodely } from "@transcodely/sdk";

const apiKey = process.env.TRANSCODELY_API_KEY;
if (!apiKey) throw new Error("set TRANSCODELY_API_KEY");
const client = new Transcodely({ apiKey });

const video = await client.videos.createFromUrl({
  appId: process.env.TRANSCODELY_APP_ID,
  url: "https://example.com/source.mp4",
  title: "Launch demo",
  visibility: "public",
});

console.log(video.id, video.status); // "vid_a1b2c3d4e5f6g7" "processing"

// embed_url is the page to hand a person. It is populated only once the video
// is ready and is never populated for a private video.
for await (const event of client.videos.watch(video.id)) {
  const v = event.video;
  if (!v) continue;
  console.log(v.status);
  if (v.status === "ready") {
    console.log(v.embedUrl);
    break;
  }
  if (v.status === "error") throw new Error(`video ${v.id} failed`);
}
