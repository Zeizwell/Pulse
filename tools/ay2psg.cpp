// ZXAYEMUL -> Pulse PSG. Uses PICARD-MUSICA's MIT AyEmul and Z80.
#include "core/chiptune/ayemul.h"
#include <algorithm>
#include <cstring>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <vector>
#include <string>
namespace fs = std::filesystem;
using namespace soundsinth::chiptune;
using Bytes = std::vector<uint8_t>;

struct Capture {
    Bytes out = Bytes(16);
    int previous[14];
    bool extra = false, audible = false, dense = false;
    unsigned writes = 0;
    Capture() {
        std::memcpy(out.data(), "PSG\x1a", 4);
        std::fill_n(previous, 14, -1);
    }
    static void write(void *ctx, uint32_t, uint32_t chip, uint8_t r, uint8_t v) {
        auto &s = *static_cast<Capture *>(ctx);
        if (chip || r >= 14) { s.extra = true; return; }
        // Shape writes restart the envelope even if the value is unchanged.
        if (r != 13 && s.previous[r] == v) return;
        s.previous[r] = v;
        if (r >= 8 && r <= 10 && (v & 31)) s.audible = true;
        if (++s.writes > 32) { s.dense = true; return; }
        s.out.push_back(r);
        s.out.push_back(v);
    }
};

static std::string convert(Bytes &src, const fs::path &dest, unsigned index) {
    src[17] = static_cast<uint8_t>(index);
    Bytes ram(AyEmul::kMemBytes);
    AyEmul ay;
    if (!ay.open(src.data(), static_cast<uint32_t>(src.size()), ram.data())) return "invalid";
    if (ay.length() > 65280) return "duration";
    Capture c;
    AySink sink{&c, Capture::write};
    while (!ay.done()) {
        c.out.push_back(255);
        c.writes = 0;
        ay.frame(sink);
        if (c.extra) return "other-chip";
        if (c.dense) return "dense";
        if (c.out.size() > 480 * 1024) return "size";
    }
    if (!c.audible) return ay.beeper_toggles() ? "beeper" : "silent";
    std::ofstream file(dest, std::ios::binary);
    file.write(reinterpret_cast<const char *>(c.out.data()), c.out.size());
    file.close();
    if (!file) throw std::runtime_error("PSG write failed");
    return ay.beeper_toggles() ? "AY+beeper" : "AY";
}

int wmain(int argc, wchar_t **argv) try {
    if (argc != 3) { std::cerr << "ay2psg input_folder new_output_folder\n"; return 2; }
    fs::path root(argv[1]), target(argv[2]);
    std::vector<fs::path> files;
    for (auto &f : fs::recursive_directory_iterator(root)) {
        if (f.is_regular_file() && !_wcsicmp(f.path().extension().c_str(), L".ay"))
            files.push_back(f.path().lexically_relative(root));
    }
    if (files.empty() || !fs::create_directories(target)) return 2;
    std::ofstream report(target / "report.tsv");
    report << "source\tsong\tstatus\toutput\n";
    int errors = 0;
    #pragma omp parallel for schedule(dynamic) num_threads(6) reduction(+:errors)
    for (int i=0; i<static_cast<int>(files.size()); ++i) {
        try {
            auto rel = files[i];
            auto n = fs::file_size(root / rel);
            if (n < 20 || n > 1048576) throw std::runtime_error("size");
            Bytes data(n);
            std::ifstream in(root / rel, std::ios::binary);
            if (!in.read(reinterpret_cast<char *>(data.data()), n) ||
                !AyEmul::sniff(data.data(), static_cast<uint32_t>(n))) throw std::runtime_error("header");
            auto dir = rel.parent_path();
            if (data[16]) dir /= rel.filename();
            fs::create_directories(target / dir);
            for (unsigned j=0; j<=data[16]; ++j) {
                auto name = rel.stem();
                if (data[16]) name += L" - " + std::to_wstring(1001+j).substr(1);
                auto out = dir / (name += L".psg");
                auto status = convert(data, target / out, j);
                #pragma omp critical
                report << rel.u8string() << '\t' << j+1 << '\t' << status << '\t'
                       << (status.substr(0,2)=="AY" ? out.u8string() : "") << '\n';
            }
        } catch (const std::exception &e) {
            #pragma omp critical
            std::cerr << files[i].u8string() << ": " << e.what() << '\n';
            ++errors;
        }
    }
    report.close();
    return errors || !report ? 1 : 0;
} catch (const std::exception &e) { std::cerr << e.what() << '\n'; return 1; }
