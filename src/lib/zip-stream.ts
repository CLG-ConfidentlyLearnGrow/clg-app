// Summary: makes a .zip file piece by piece, so a large download (such as
// "Download your information" with documents in it) can start straight
// away and is never held in memory all at once.
//
// Files are stored as they are, not squeezed smaller: documents and photos
// are already compressed, and storing keeps this short and fast. Uses only
// Node's own tools, so the app needs no extra package.
import "server-only"; // Makes sure this only ever runs on the server.
import { crc32 } from "node:zlib"; // Node's built-in checksum, which every .zip entry needs.

// One file to put in the .zip.
export type ZipEntry = { name: string; data: Uint8Array; modified?: Date }; // Its path inside the .zip, its contents, and when it was last changed (optional).

// Turns a date into the old two-number date and time that .zip files use.
function dosDateTime(d: Date): { time: number; date: number } {
  const year = Math.max(1980, d.getFullYear()); // .zip dates cannot go before 1980.
  const time = (d.getHours() << 11) | (d.getMinutes() << 5) | Math.floor(d.getSeconds() / 2); // Hours, minutes and seconds (in 2-second steps) packed into one number.
  const date = ((year - 1980) << 9) | ((d.getMonth() + 1) << 5) | d.getDate(); // Year, month and day packed into one number.
  return { time, date }; // Hands both back.
} // End of dosDateTime.

// Makes the .zip as a stream: each file is sent as soon as it is ready, then
// the table of contents at the end. `entries` gives the files one at a time.
export function zipStream(entries: AsyncIterable<ZipEntry>): ReadableStream<Uint8Array> {
  const encoder = new TextEncoder(); // Turns file names into bytes.
  const central: Uint8Array[] = []; // The table of contents, built up as files are sent.
  let offset = 0; // How many bytes have been sent so far (each file's start is recorded).
  let count = 0; // How many files have been sent.
  const iterator = entries[Symbol.asyncIterator](); // Steps through the files one at a time.
  let finished = false; // Whether the end of the .zip has been sent.

  return new ReadableStream<Uint8Array>({ // A stream the browser reads from:
    async pull(controller) { // each time it wants more,
      if (finished) return; // (nothing left once the end is sent)
      const next = await iterator.next(); // gets the next file.
      if (next.done) { // No more files: sends the table of contents and the end record.
        let size = 0; // The table of contents' size.
        for (const part of central) { // For each entry in it:
          controller.enqueue(part); // sends it,
          size += part.length; // and adds up its size.
        } // End of the table of contents.
        const end = new DataView(new ArrayBuffer(22)); // The end record (22 bytes):
        end.setUint32(0, 0x06054b50, true); // its marker,
        end.setUint16(8, count, true); // how many files on this disk,
        end.setUint16(10, count, true); // how many files in all,
        end.setUint32(12, size, true); // the table of contents' size,
        end.setUint32(16, offset, true); // and where it starts.
        controller.enqueue(new Uint8Array(end.buffer)); // Sends the end record.
        finished = true; // Marks the .zip as complete.
        controller.close(); // Tells the browser the file is done.
        return; // Stops here.
      } // End of the last step.

      const { name, data, modified } = next.value; // The file's path, contents and date.
      const nameBytes = encoder.encode(name); // The path as bytes.
      const checksum = crc32(data) >>> 0; // The file's checksum (as an unsigned number).
      const { time, date } = dosDateTime(modified ?? new Date()); // Its date, in .zip form.

      const local = new DataView(new ArrayBuffer(30)); // The file's own header (30 bytes, then the name):
      local.setUint32(0, 0x04034b50, true); // its marker,
      local.setUint16(4, 20, true); // the .zip version needed to open it,
      local.setUint16(6, 0x0800, true); // a flag saying the name is in UTF-8 (so any letters work),
      local.setUint16(8, 0, true); // stored, not compressed,
      local.setUint16(10, time, true); // its time,
      local.setUint16(12, date, true); // its date,
      local.setUint32(14, checksum, true); // its checksum,
      local.setUint32(18, data.length, true); // its stored size,
      local.setUint32(22, data.length, true); // its real size (the same),
      local.setUint16(26, nameBytes.length, true); // and how long its name is.
      controller.enqueue(new Uint8Array(local.buffer)); // Sends the header,
      controller.enqueue(nameBytes); // the name,
      controller.enqueue(data); // and the file itself.

      const entry = new DataView(new ArrayBuffer(46)); // Its line in the table of contents (46 bytes, then the name):
      entry.setUint32(0, 0x02014b50, true); // its marker,
      entry.setUint16(4, 20, true); // the .zip version that made it,
      entry.setUint16(6, 20, true); // the version needed to open it,
      entry.setUint16(8, 0x0800, true); // the UTF-8 name flag,
      entry.setUint16(10, 0, true); // stored, not compressed,
      entry.setUint16(12, time, true); // its time,
      entry.setUint16(14, date, true); // its date,
      entry.setUint32(16, checksum, true); // its checksum,
      entry.setUint32(20, data.length, true); // its stored size,
      entry.setUint32(24, data.length, true); // its real size,
      entry.setUint16(28, nameBytes.length, true); // how long its name is,
      entry.setUint32(42, offset, true); // and where its header starts.
      central.push(new Uint8Array(entry.buffer), nameBytes); // Keeps the line and name for the end.

      offset += 30 + nameBytes.length + data.length; // Moves the running total past this file.
      count += 1; // Counts the file.
    }, // End of pull.
    async cancel() { // If the person stops the download:
      await iterator.return?.(); // stops getting files.
    }, // End of cancel.
  }); // End of the stream.
} // End of zipStream.
