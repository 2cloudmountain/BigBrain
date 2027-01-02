# The plugin google_mlkit_text_recognition mentions the recognizers of the other
# scripts. The app only packs the Latin one, and never asks for the others.
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**
