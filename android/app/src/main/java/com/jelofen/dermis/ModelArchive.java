package com.jelofen.dermis;

import java.io.*;
import java.security.*;
import java.util.*;
import java.util.function.IntConsumer;
import java.util.zip.*;

// Used both on Android and against the real release archive on the CI runner.
public final class ModelArchive {
    private static String hex(MessageDigest hash) {
        StringBuilder result = new StringBuilder();
        for (byte b : hash.digest()) result.append(String.format(Locale.ROOT, "%02x", b));
        return result.toString();
    }

    public static void unpack(InputStream input, File temp, long bytes, String sha256,
                              Map<String, Long> sizes, Map<String, String> hashes,
                              IntConsumer onProgress) throws Exception {
        MessageDigest archive = MessageDigest.getInstance("SHA-256");
        Set<String> pending = new HashSet<>(sizes.keySet());
        byte[] buffer = new byte[65536];
        class Source extends DigestInputStream {
            long count;
            Source() { super(input, archive); }
            @Override public int read(byte[] b, int off, int len) throws IOException {
                int n = super.read(b, off, len);
                if (n > 0) {
                    count += n;
                    if (count > bytes) throw new IOException("Oversized pack");
                    onProgress.accept((int)(99 * count / bytes));
                }
                return n;
            }
        }
        Source source = new Source();
        try (ZipInputStream zip = new ZipInputStream(new BufferedInputStream(source, 65536))) {
            ZipEntry entry;
            while ((entry = zip.getNextEntry()) != null) {
                String name = entry.getName();
                if (Arrays.asList("LICENSE", "LICENSE-Skintelligent.txt", "NOTICE-Spatial.txt",
                                  "manifest.json").contains(name)) {
                    if (entry.getSize() < 0 || entry.getSize() > 1048576) throw new IOException("Bad notice");
                    zip.closeEntry();
                    continue;
                }
                if (!pending.remove(name) || !name.matches("[a-z]+\\.onnx"))
                    throw new IOException("Unexpected model");
                MessageDigest hash = MessageDigest.getInstance("SHA-256");
                long length = sizes.get(name);
                long written = 0;
                try (OutputStream out = new FileOutputStream(new File(temp, name))) {
                    int n;
                    while ((n = zip.read(buffer)) != -1) {
                        written += n;
                        if (written > length) throw new IOException("Oversized model");
                        hash.update(buffer, 0, n);
                        out.write(buffer, 0, n);
                    }
                }
                if (written != length || !hex(hash).equals(hashes.get(name)))
                    throw new IOException("Invalid model");
            }
            // Buffered bytes already contributed to the digest. Drain the rest of the central directory.
            while (source.read(buffer, 0, buffer.length) != -1) {}
            if (!pending.isEmpty() || source.count != bytes || !hex(archive).equals(sha256))
                throw new IOException("Invalid archive");
        }
    }
}
