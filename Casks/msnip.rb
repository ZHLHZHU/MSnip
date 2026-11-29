cask "msnip" do
  arch arm: "arm64", intel: "x86_64"

  version "1.2.0"
  sha256 arm:   "a44fc5bea4f21fb5c876037659ebd450d2cfdff67728788d8dc6e3e54515354a",
         intel: "d3d8374b9c7c30f5f1af10a67f9bfc74f9f02b02bf64cc3835ca6171435096a7"

  url "https://github.com/xy-tuoren/MSnip/releases/download/v#{version}/MSnip-v#{version}-macOS-#{arch}.zip"
  name "MSnip"
  name "麦截"
  desc "Screenshot, annotation, pinning, recording, OCR and translation tool"
  homepage "https://github.com/xy-tuoren/MSnip"

  depends_on macos: :sonoma

  app "MSnip.app"

  postflight_steps do
    run "/usr/bin/xattr",
        args:           ["-dr", "com.apple.quarantine", "{{appdir}}/MSnip.app"],
        writable_paths: ["MSnip.app"],
        writable_base:  :appdir
  end

  zap trash: [
    "~/Library/Application Support/MSnip",
    "~/Library/Caches/top.xy.msnip",
    "~/Library/LaunchAgents/top.xy.msnip.launch.plist",
  ]
end
