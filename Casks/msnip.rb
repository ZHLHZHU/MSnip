cask "msnip" do
  version "0.9.4"
  sha256 "2efab079d3f3f634cba01cdba6533126055578c09706821c27b8c1bdc55df238"

  url "https://github.com/xy-tuoren/MSnip/releases/download/v#{version}/MSnip-v#{version}-macOS.zip"
  name "MSnip"
  name "麦截"
  desc "Screenshot, annotation, pinning, recording, OCR and translation tool"
  homepage "https://github.com/xy-tuoren/MSnip"

  depends_on macos: :monterey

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
