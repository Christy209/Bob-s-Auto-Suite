package config;

import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.InetSocketAddress;
import java.nio.charset.StandardCharsets;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;

import com.sun.net.httpserver.HttpExchange;
import com.sun.net.httpserver.HttpHandler;
import com.sun.net.httpserver.HttpServer;

/**
 * ExecutionConfigServer - Lightweight REST API Server for execution mode configuration.
 * This server runs on localhost and provides endpoints to set/get execution configuration.
 */
public class ExecutionConfigServer {
    // Use a thread-safe map to hold configuration like mode and browser
    private static final Map<String, String> config = new ConcurrentHashMap<>();
    private static final int port = 8080;

    static {
        // Default configuration
        config.put("mode", "normal");
        config.put("browser", "chrome");
    }

    public static void main(String[] args) {
        try {
            HttpServer server = HttpServer.create(new InetSocketAddress("localhost", port), 0);

            server.createContext("/api/config", new ConfigHandler());
            server.createContext("/api/health", new HealthHandler());

            server.setExecutor(null); // Use the default single-threaded executor
            server.start();

            System.out.println("╔════════════════════════════════════════════════════════════╗");
            System.out.println("║  ExecutionConfigServer started on http://localhost:" + port + "   ║");
            System.out.println("╚════════════════════════════════════════════════════════════╝");
        } catch (IOException e) {
            System.err.println("Failed to start server: " + e.getMessage());
            e.printStackTrace();
            System.exit(1);
        }
    }

    static class HealthHandler implements HttpHandler {
        @Override
        public void handle(HttpExchange exchange) throws IOException {
            sendResponse(exchange, 200, "{\"status\":\"ok\"}");
        }
    }

    static class ConfigHandler implements HttpHandler {
        @Override
        public void handle(HttpExchange exchange) throws IOException {
            try {
                if ("POST".equalsIgnoreCase(exchange.getRequestMethod())) {
                    // Update the configuration
                    String body = readRequestBody(exchange);
                    String modeValue = parseJsonValue(body, "mode");
                    if (modeValue != null) {
                        config.put("mode", modeValue);
                    }

                    String browserValue = parseJsonValue(body, "browser");
                    if (browserValue != null) {
                        config.put("browser", browserValue);
                    }
                    System.out.println("[Config Server] Config updated: " + config.toString());
                    sendResponse(exchange, 200, "{\"success\":true, \"config\":" + mapToJson(config) + "}");
                } else if ("GET".equalsIgnoreCase(exchange.getRequestMethod())) {
                    // Return the current configuration
                    sendResponse(exchange, 200, mapToJson(config));
                } else {
                    sendResponse(exchange, 405, "{\"error\":\"Method not allowed\"}");
                }
            } catch (Exception e) {
                sendResponse(exchange, 500, "{\"error\":\"" + e.getMessage() + "\"}");
            }
        }
    }

    private static String readRequestBody(HttpExchange exchange) throws IOException {
        try (InputStream is = exchange.getRequestBody();
             ByteArrayOutputStream result = new ByteArrayOutputStream()) {
            byte[] buffer = new byte[1024];
            int length;
            while ((length = is.read(buffer)) != -1) {
                result.write(buffer, 0, length);
            }
            return result.toString(StandardCharsets.UTF_8.name());
        }
    }

    private static void sendResponse(HttpExchange exchange, int statusCode, String response) throws IOException {
        exchange.getResponseHeaders().set("Content-Type", "application/json");
        byte[] responseBytes = response.getBytes(StandardCharsets.UTF_8);
        exchange.sendResponseHeaders(statusCode, responseBytes.length);
        try (OutputStream os = exchange.getResponseBody()) {
            os.write(responseBytes);
        }
    }

    private static String mapToJson(Map<String, String> map) {
        StringBuilder sb = new StringBuilder();
        sb.append("{");
        boolean first = true;
        for (Map.Entry<String, String> entry : map.entrySet()) {
            if (!first) {
                sb.append(",");
            }
            sb.append("\"").append(entry.getKey()).append("\":\"").append(entry.getValue()).append("\"");
            first = false;
        }
        sb.append("}");
        return sb.toString();
    }

    /**
     * Safely parses a value from a simple JSON string without external libraries.
     * @param json The JSON string.
     * @param key The key to find.
     * @return The found value, or null.
     */
    private static String parseJsonValue(String json, String key) {
        try {
            String keyPattern = "\"" + key + "\":\"";
            int startIndex = json.indexOf(keyPattern);
            if (startIndex == -1) return null;

            startIndex += keyPattern.length();
            int endIndex = json.indexOf("\"", startIndex);
            if (endIndex == -1) return null;

            return json.substring(startIndex, endIndex);
        } catch (Exception e) {
            return null; // Parsing failed
        }
    }
}