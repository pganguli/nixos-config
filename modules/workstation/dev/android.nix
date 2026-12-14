# Android app development from the command line: SDK, NDK, emulator, Gradle, Kotlin.
#
# The SDK is in the Nix store, so it is read-only: Gradle and sdkmanager can't
# download missing parts. If a build fails with "Failed to find target android-NN"
# or "Failed to find Build Tools revision X", add that version below and rebuild.
# Versions on offer: pkgs/development/mobile/androidenv/repo.json in nixpkgs.
#
# Emulator: create a device once, then start it (/dev/kvm is already open to you):
#   avdmanager create avd -n pixel -d pixel_9 -k "system-images;android-36;google_apis;x86_64"
#   emulator -avd pixel
# The device lives in ~/.android/avd, outside the store.
{ pkgs, lib, ... }:
let
  android = pkgs.androidenv.composeAndroidPackages {
    # compileSdk: 36 (Android 16), 36.1 (Android 16 QPR2) and 37 (Android 17)
    platformVersions = [ "36" "36.1" "37.0" ];
    # Each Android Gradle Plugin release asks for a specific build-tools version
    buildToolsVersions = [ "35.0.0" "36.0.0" "36.1.0" "latest" ];
    # cmake comes by default on x86_64 (for externalNativeBuild)
    includeNDK = true;   # C/C++ via JNI (about 2 GB; drop it if you only write Kotlin/Java)
    includeEmulator = true;
    includeSystemImages = true;   # one per platform version above
    systemImageTypes = [ "google_apis" ];   # Google APIs, rootable ("adb root")
    abiVersions = [ "x86_64" ];             # runs on KVM; arm images are slow to emulate
    includeSources = false;
  };
  sdk = android.androidsdk;
  sdkRoot = "${sdk}/libexec/android-sdk";
  newestBuildTools = lib.last (lib.sort lib.versionOlder (map (p: p.version) android.build-tools));
  ndkVersion = (lib.head android.ndk-bundles).version;
in {
  # Android SDK license (the build fails without it)
  nixpkgs.config.android_sdk.accept_license = true;

  environment.variables = {
    ANDROID_HOME = sdkRoot;
    ANDROID_SDK_ROOT = sdkRoot;   # older tools still read this name
    ANDROID_NDK_ROOT = "${sdkRoot}/ndk/${ndkVersion}";
    # Gradle downloads its own aapt2 binary from Maven. It runs through nix-ld,
    # but the SDK's copy is patched for NixOS, so use that one.
    GRADLE_OPTS = "-Dorg.gradle.project.android.aapt2FromMavenOverride=${sdkRoot}/build-tools/${newestBuildTools}/aapt2";
  };

  environment.systemPackages = with pkgs; [
    # sdkmanager, avdmanager, emulator, adb, fastboot, apksigner, zipalign, aapt2... on the PATH
    sdk

    # Builds: projects bring their own ./gradlew; this gradle is for "gradle init"
    # and projects without a wrapper. JDK 21 comes from programs.java (languages.nix).
    gradle
    kotlin   # kotlinc, for scripts and quick tests outside Gradle

    # Kotlin lint and format
    ktlint ktfmt detekt

    # Kotlin language server for Neovim (home/files/nvim/plugin/40_lsp.lua)
    kotlin-language-server

    # Packaging and inspection
    bundletool   # .aab -> .apks, install an app bundle on a device
    apktool      # decode/rebuild an APK's resources and smali
    jadx         # decompile an APK to Java

    scrcpy   # mirror and control a phone over adb
  ];
}
