import com.jelofen.dermis.ModelArchive;
import java.io.*;
import java.util.*;

public class CheckArchive {
    public static void main(String[] args) throws Exception {
        Map<String, Long> sizes = new HashMap<>();
        Map<String, String> hashes = new HashMap<>();
        Scanner scanner = new Scanner(System.in);
        long bytes = scanner.nextLong();
        String digest = scanner.next();
        while (scanner.hasNext()) {
            String name = scanner.next();
            sizes.put(name, scanner.nextLong());
            hashes.put(name, scanner.next());
        }
        if (sizes.size() != 5) throw new AssertionError();
        File folder = new File(args[0]);
        try (InputStream input = new FileInputStream("dermis-model-bundle.zip")) {
            ModelArchive.unpack(input, folder, bytes, digest, sizes, hashes, n -> {});
        }
        if (folder.list().length != sizes.size()) throw new AssertionError();
    }
}
