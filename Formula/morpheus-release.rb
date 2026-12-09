class MorpheusRelease < Formula
  desc "Modeling environment for multi-cellular systems biology"
  homepage "https://morpheus.gitlab.io/"
  license "BSD-3-Clause"
  head "https://gitlab.com/morpheus.lab/morpheus.git", branch: "release_2.4.2"

  # option "with-sbml", "Enable SBML import via the internal libSBML build"

  depends_on "boost" => :build
  depends_on "cmake" => :build
  depends_on "doxygen" => :build
  depends_on "ginkgo"
  depends_on "gnuplot"
  depends_on "graphviz"
  depends_on "hdf5"
  depends_on "libtiff"
  depends_on "qt"
  depends_on "brewsci/bio/libsbml" => :recommended # Generates --without-libsbml option
  depends_on "ffmpeg" => :recommended # Runtime dependencies

  uses_from_macos "bzip2"
  uses_from_macos "libxml2"
  uses_from_macos "zlib"

  on_macos do
    depends_on "libomp"
  end

  # Needs patched xtensor version until https://github.com/xtensor-stack/xtensor/issues/2892 is fixed
  resource "xtensor" do
    url "https://github.com/xtensor-stack/xtensor/archive/refs/tags/0.27.1.tar.gz"
    sha256 "117c192ae3b7c37c0156dedaa88038e0599a6b264666c3c6c2553154b500fe23"
  end

  resource "xsimd" do
    url "https://github.com/xtensor-stack/xsimd/archive/refs/tags/13.2.0.tar.gz"
    sha256 "edd8cd3d548c185adc70321c53c36df41abe64c1fe2c67bc6d93c3ecda82447a"
  end

  resource "xtl" do
    url "https://github.com/xtensor-stack/xtl/archive/refs/tags/0.8.0.tar.gz"
    sha256 "ee38153b7dd0ec84cee3361f5488a4e7e6ddd26392612ac8821cbc76e740273a"
  end

  resource "xtensor-blas" do
    url "https://github.com/xtensor-stack/xtensor-blas/archive/refs/tags/0.23.0.tar.gz"
    sha256 "3411f56d243b92a22fe3a259bc8b414d851ab167b9d30700a1776c9908e0b595"
  end

  resource "highfive" do
    url "https://github.com/highfive-devs/highfive/archive/refs/tags/v3.3.0.tar.gz"
    sha256 "325cfbcf0c0296a6dd26f3b088801b7ebb8d6f109c0565c11d2d8c4af3253bff"
  end

  resource "libsbml" do
    url "https://github.com/sbmlteam/libsbml/archive/refs/tags/v5.20.2.tar.gz"
    sha256 "a196cab964b0b41164d4118ef20523696510bbfd264a029df00091305a1af540"
  end

  def install
    resource("xtl").stage do
      mkdir "build" do
        system "cmake", "-S", "..", "-B", ".",
               "-DBUILD_TESTS=OFF",
               *std_cmake_args(install_prefix: buildpath)
        system "cmake", "--build", "."
        system "cmake", "--install", "."
      end
    end

    resource("xsimd").stage do
      mkdir "build" do
        system "cmake", "-S", "..", "-B", ".",
               "-DBUILD_TESTS=OFF",
               *std_cmake_args(install_prefix: buildpath)
        system "cmake", "--build", "."
        system "cmake", "--install", "."
      end
    end

    # Needs patched xtensor version until https://github.com/xtensor-stack/xtensor/issues/2892 is fixed
    resource("xtensor").stage do
      system "git", "apply", buildpath/"3rdparty/xtensor/xassign.patch"
      mkdir "build" do
        system "cmake", "-S", "..", "-B", ".",
               "-DXTENSOR_USE_OPENMP=ON",
               "-DXTENSOR_USE_SIMD=ON",
               "-DBUILD_TESTS=OFF",
               *std_cmake_args(install_prefix: buildpath)
        system "cmake", "--build", "."
        system "cmake", "--install", "."
      end
    end

    resource("xtensor-blas").stage do
      mkdir "build" do
        system "cmake", "-S", "..", "-B", ".",
               "-DBUILD_TESTS=OFF",
               *std_cmake_args(install_prefix: buildpath)
        system "cmake", "--build", "."
        system "cmake", "--install", "."
      end
    end

    resource("highfive").stage do
      mkdir "build" do
        system "cmake", "-S", "..", "-B", ".",
               "-DBUILD_TESTS=OFF",
               "-DHIGHFIVE_UNIT_TESTS=OFF",
               *std_cmake_args(install_prefix: buildpath)
        system "cmake", "--build", "."
        system "cmake", "--install", "."
      end
    end

    #resource("libsbml").stage do
    #  mkdir "build" do
    #    system "cmake", "-S", "..", "-B", ".",
    #           "-DLIBSBML_SKIP_SHARED_LIBRARY=ON",
    #           "-DWITH_CPP_NAMESPACE=OFF",
    #           "-DWITH_JAVA=OFF",
    #           "-DWITH_PYTHON=OFF",
    #           "-DWITH_SWIG=OFF",
    #           "-DWITH_LIBXML=ON",
    #           "-DWITH_BZIP2=OFF",
    #           "-DENABLE_COMP=ON",
    #           "-DENABLE_DISTRIB=ON",
    #           *std_cmake_args(install_prefix: buildpath)
    #    system "cmake", "--build", "."
    #    system "cmake", "--install", "."
    #  end
    #end

    # Avoid statically linking to Boost libraries when `-DBUILD_TESTING=OFF`
    cmakelists = ["CMakeLists.txt", "morpheus/CMakeLists.txt"]
    inreplace cmakelists, "set(Boost_USE_STATIC_LIBS ON)", "set(Boost_USE_STATIC_LIBS OFF)"

    # Workaround for newer Clang
    # error: a template argument list is expected after a name prefixed by the template keyword
    ENV.append_to_cflags "-Wno-missing-template-arg-list-after-template-kw" if OS.mac?

    # use branch name and Git commit hash as binary suffix
    branch_name = self.class.head.specs[:branch]
    git_commit = `git rev-parse HEAD`.strip[0, 7]
    binary_suffix = "#{branch_name}-#{git_commit}"

    args = [
      "-DCMAKE_PREFIX_PATH=#{buildpath}",
      "-DMORPHEUS_BINARY_SUFFIX=#{binary_suffix}",
    ]

    if OS.mac?
      args << "-DMORPHEUS_RELEASE_BUNDLE=ON"
      args << "-DBREW_FORMULA_DEPLOYMENT=ON"

      # SBML import currently disabled by default due to libSBML build errors with some macOS SDKs
      args << "-DMORPHEUS_SBML=OFF" if build.without? "libsbml"
    end

    system "cmake", "-S", ".", "-B", "build", *args, *std_cmake_args
    system "cmake", "--build", "build"
    system "cmake", "--install", "build"

    return unless OS.mac?

    bin.install_symlink "#{prefix}/Morpheus.app/Contents/MacOS/morpheus-#{binary_suffix}" => "morpheus"
    bin.install_symlink "#{prefix}/Morpheus.app/Contents/MacOS/morpheus-#{binary_suffix}-gui" => "morpheus-gui"

    # Set PATH environment variable including Homebrew prefix in macOS app bundle
    inreplace "#{prefix}/Morpheus.app/Contents/Info.plist", "HOMEBREW_BIN_PATH", "#{HOMEBREW_PREFIX}/bin"

    # Capture opt_prefix in post-install 
    (libexec/"post-install").write <<~SH
      #!/bin/sh
      [ "$(uname -m)" = "arm64" ] || exit 0
      exec /usr/bin/codesign -f -s - "#{opt_prefix}/Morpheus.app"
    SH
    chmod 0755, libexec/"post-install"  
  end

  post_install_steps do
    on_macos do
      # Sign to ensure proper execution of the app bundle
      run "post-install", base: :libexec
    end
  end

  def caveats
    on_macos do
      branch_name = self.class.head.specs[:branch]
      <<~EOS
        To start the Morpheus GUI, type the following command:

          morpheus-gui

        Or add Morpheus to your Applications folder with:

          ln -sf #{opt_prefix}/Morpheus.app /Applications/Morpheus-#{branch_name}.app

        For more information about this branch, visit: https://gitlab.com/morpheus.lab/morpheus/-/tree/#{branch_name}
      EOS
    end
  end

  test do
    (testpath/"test.xml").write <<~XML
      <?xml version='1.0' encoding='UTF-8'?>
      <MorpheusModel version="4">
          <Description>
              <Details></Details>
              <Title></Title>
          </Description>
          <Space>
              <Lattice class="linear">
                  <Neighborhood>
                      <Order>1</Order>
                  </Neighborhood>
                  <Size value="100,  0.0,  0.0" symbol="size"/>
              </Lattice>
              <SpaceSymbol symbol="space"/>
          </Space>
          <Time>
              <StartTime value="0"/>
              <StopTime value="0"/>
              <TimeSymbol symbol="time"/>
          </Time>
          <Analysis>
              <ModelGraph include-tags="#untagged" format="dot" reduced="false"/>
          </Analysis>
      </MorpheusModel>
    XML

    assert_match "Simulation finished", shell_output("#{bin}/morpheus --file test.xml")
  end
end
