package linetrace;

import java.lang.reflect.Array;
import java.lang.reflect.Field;
import java.lang.reflect.Modifier;
import java.util.StringJoiner;

// Turns a value into the short text that a student sees next to the variable.
final class Format {
    static final int MAX = 100;

    private Format() {
    }

    static String value(Object value) {
        String text;
        try {
            text = text(value, 0);
        } catch (Throwable e) {
            text = "<?>";
        }
        return text.length() > MAX ? text.substring(0, MAX - 3) + "..." : text;
    }

    static String character(char c) {
        return "'" + escape(String.valueOf(c), '\'') + "'";
    }

    private static String text(Object value, int depth) throws Exception {
        if (value == null) return "null";
        if (value instanceof CharSequence s) return "\"" + escape(s.toString(), '"') + "\"";
        if (value instanceof Character c) return character(c);
        var type = value.getClass();
        var ballerina = ballerinaText(type, value, depth);
        if (ballerina != null) return ballerina;
        if (type.isArray()) {
            var parts = new StringJoiner(", ", "[", "]");
            for (int i = 0; i < Array.getLength(value) && i < MAX; i++) parts.add(text(Array.get(value, i), depth + 1));
            return parts.toString();
        }
        // Groovy keeps a local variable that a closure shares in a Reference.
        if (isA(type, "groovy.lang.Reference")) return text(type.getMethod("get").invoke(value), depth);
        if (type.isHidden() || type.isSynthetic() || isA(type, "groovy.lang.Closure")) return "<lambda>";
        if (type.getMethod("toString").getDeclaringClass() != Object.class) return value.toString();
        // An object of the student's own class with no toString of its own would show its address in memory.
        if (depth > 1) return type.getSimpleName();
        var parts = new StringJoiner(", ", type.getSimpleName() + " { ", " }").setEmptyValue(type.getSimpleName());
        for (var c = type; c != null && c != Object.class; c = c.getSuperclass()) {
            for (Field field : c.getDeclaredFields()) {
                if (Modifier.isStatic(field.getModifiers()) || field.isSynthetic() || field.getName().contains("$")) continue;
                if (!field.trySetAccessible()) continue;
                parts.add(field.getName() + " = " + text(field.get(value), depth + 1));
            }
        }
        return parts.toString();
    }

    // Ballerina's values show as Ballerina writes them in code, such as "maze" for a string.
    // Ballerina writes an object as "object" and a number, so an object shows its class and fields,
    // such as Counter {count: 1}. The runtime is found by reflection, so this jar works without it.
    private static String ballerinaText(Class<?> type, Object value, int depth) throws Exception {
        if (!implementsInterface(type, "io.ballerina.runtime.api.values.BValue")) return null;
        if (implementsInterface(type, "io.ballerina.runtime.api.values.BObject")) {
            var name = type.getMethod("getType").invoke(value);
            name = name.getClass().getMethod("getName").invoke(name);
            if (depth > 1) return String.valueOf(name);
            var parts = new StringJoiner(", ", name + " {", "}");
            for (Field field : type.getDeclaredFields()) {
                if (Modifier.isStatic(field.getModifiers()) || field.isSynthetic() || field.getName().contains("$")) continue;
                if (!field.trySetAccessible()) continue;
                parts.add(field.getName() + ": " + text(field.get(value), depth + 1));
            }
            return parts.toString();
        }
        var utils = Class.forName("io.ballerina.runtime.api.utils.StringUtils", false, type.getClassLoader());
        return (String) utils.getMethod("getExpressionStringValue", Object.class).invoke(null, value);
    }

    private static boolean implementsInterface(Class<?> type, String name) {
        for (var c = type; c != null; c = c.getSuperclass()) {
            for (var i : c.getInterfaces()) {
                if (i.getName().equals(name) || implementsInterface(i, name)) return true;
            }
        }
        return false;
    }

    private static boolean isA(Class<?> type, String name) {
        for (var c = type; c != null; c = c.getSuperclass()) {
            if (c.getName().equals(name)) return true;
        }
        return false;
    }

    private static String escape(String text, char quote) {
        var out = new StringBuilder();
        for (char c : text.toCharArray()) {
            switch (c) {
                case '\\' -> out.append("\\\\");
                case '\n' -> out.append("\\n");
                case '\t' -> out.append("\\t");
                case '\r' -> out.append("\\r");
                default -> {
                    if (c == quote) out.append('\\');
                    out.append(c);
                }
            }
        }
        return out.toString();
    }
}
