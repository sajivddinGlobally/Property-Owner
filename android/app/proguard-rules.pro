# Razorpay (MMC online payment) - release build mein checkout na toote
# Checkout ek WebView hai jo JS se native ko payment ka result bhejta hai - ye methods R8 na hataye
-keepclassmembers class * {
    @android.webkit.JavascriptInterface <methods>;
}
-keepattributes JavascriptInterface
-keepattributes *Annotation*
-dontwarn com.razorpay.**
-keep class com.razorpay.** {*;}
-optimizations !method/inlining/*
-keepclasseswithmembers class * {
  public void onPayment*(...);
}
