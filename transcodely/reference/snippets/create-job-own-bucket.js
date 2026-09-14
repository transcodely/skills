// Transcode into a bucket you own. Enum members are TS enums, not strings:
// note that Resolution keeps its RESOLUTION_ prefix while VideoCodec and
// OutputFormat drop theirs.
import {
  Transcodely,
  OutputFormat,
  VideoCodec,
  Resolution,
  QualityTier,
} from "@transcodely/sdk";

const client = new Transcodely({ apiKey: process.env.TRANSCODELY_API_KEY });

const job = await client.jobs.create({
  inputUrl: "https://example.com/source.mp4",
  outputOriginId: process.env.TRANSCODELY_ORIGIN_ID,
  outputPathTemplate: "videos/{job_id}/",
  outputs: [
    {
      type: OutputFormat.ADAPTIVE,
      video: [
        {
          codec: VideoCodec.H264,
          resolution: Resolution.RESOLUTION_1080P,
          quality: QualityTier.STANDARD,
        },
        {
          codec: VideoCodec.H264,
          resolution: Resolution.RESOLUTION_720P,
          quality: QualityTier.STANDARD,
        },
        {
          codec: VideoCodec.H264,
          resolution: Resolution.RESOLUTION_480P,
          quality: QualityTier.ECONOMY,
        },
      ],
      audio: [{ language: "eng", isDefault: true }],
    },
  ],
});

console.log(job.id); // "job_a1b2c3d4e5f6"
