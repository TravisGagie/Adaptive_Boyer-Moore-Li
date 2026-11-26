// topk_filter K < ropebwt3-mem-output > filtered: for each read (consecutive lines with the same name), keep the
// MEMs whose length is at least the K-th longest length, so the K longest with ties at the K-th place. Lines are
// passed through unchanged, in input order. Built by run4.sh: g++ -O2 -o topk_filter topk_filter.cpp
#include <algorithm>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <string>
#include <vector>

int main(int argc, char **argv) {
    if (argc != 2) { fprintf(stderr, "usage: topk_filter K\n"); return 1; }
    size_t K = strtoul(argv[1], 0, 10);
    std::string cur, name;
    std::vector<std::pair<long, std::string>> lines;   // (length, line)
    std::vector<long> lens;
    auto flush = [&]() {
        if (lines.empty()) return;
        lens.clear();
        for (auto &x : lines) lens.push_back(x.first);
        long cut = 0;
        if (lens.size() > K) { std::nth_element(lens.begin(), lens.begin() + (K - 1), lens.end(), std::greater<long>()); cut = lens[K - 1]; }
        for (auto &x : lines) if (x.first >= cut) fputs(x.second.c_str(), stdout);
        lines.clear();
    };
    char *buf = 0; size_t cap = 0; ssize_t n;
    while ((n = getline(&buf, &cap, stdin)) > 0) {
        char *t1 = strchr(buf, '\t'); if (!t1) continue;
        char *t2 = strchr(t1 + 1, '\t'); if (!t2) continue;
        name.assign(buf, t1 - buf);
        long s = strtol(t1 + 1, 0, 10), e = strtol(t2 + 1, 0, 10);
        if (name != cur) { flush(); cur = name; }
        lines.emplace_back(e - s, std::string(buf, n));
    }
    flush();
    free(buf);
    return 0;
}
