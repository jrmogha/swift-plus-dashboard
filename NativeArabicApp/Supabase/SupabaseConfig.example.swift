import Foundation

// Prefer NativeArabicApp/Config/Supabase.local.xcconfig or runtime environment
// injection for concrete local values. Keep this example sanitized.
// Never put a Supabase service-role key in an Apple client.
enum SupabaseConfigExample {
    static let url = URL(string: "https://YOUR_PROJECT.supabase.co")!
    static let anonKey = "YOUR_PUBLIC_PUBLISHABLE_KEY"
}
