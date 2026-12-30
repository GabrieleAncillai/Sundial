# ONNX Runtime and OpenCV expose JNI entry points and reflectively loaded
# classes that R8 cannot see. Keep their Java layer intact; the native
# libraries themselves are unaffected by shrinking.
-keep class ai.onnxruntime.** { *; }
-dontwarn ai.onnxruntime.**
-keep class org.opencv.** { *; }
-dontwarn org.opencv.**
