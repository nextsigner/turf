// Oclusión ambiental por vértice: cuánto cielo ve cada punto del auto (con el piso abajo).
// Uso: oclusion entrada.bin salida.bin rayos   (entrada: nv, nf, pos, normales, caras; salida: nv float)
#include <cstdio>
#include <cstdlib>
#include <cmath>
#include <vector>
#include <algorithm>
#include <random>
#include <thread>
using namespace std;
struct V { float x, y, z; };
static V operator-(V a, V b) { return {a.x-b.x, a.y-b.y, a.z-b.z}; }
static V cr(V a, V b) { return {a.y*b.z-a.z*b.y, a.z*b.x-a.x*b.z, a.x*b.y-a.y*b.x}; }
static float dt(V a, V b) { return a.x*b.x + a.y*b.y + a.z*b.z; }
struct Nodo { V a, b; int izq, der, ini, n; };
vector<V> P, N; vector<int> F, ord; vector<Nodo> T; vector<V> C;
static int armar(int i, int j) {
    Nodo k; k.a = {1e9, 1e9, 1e9}; k.b = {-1e9, -1e9, -1e9}; k.izq = k.der = -1; k.ini = i; k.n = j - i;
    for (int q = i; q < j; q++) for (int e = 0; e < 3; e++) { V p = P[F[3*ord[q]+e]]; k.a = {min(k.a.x, p.x), min(k.a.y, p.y), min(k.a.z, p.z)}; k.b = {max(k.b.x, p.x), max(k.b.y, p.y), max(k.b.z, p.z)}; }
    int id = T.size(); T.push_back(k); if (j - i <= 4) return id;
    V d = k.b - k.a; int eje = d.x > d.y ? (d.x > d.z ? 0 : 2) : (d.y > d.z ? 1 : 2); int m = (i + j) / 2;
    nth_element(ord.begin()+i, ord.begin()+m, ord.begin()+j, [&](int a, int b) { return (&C[a].x)[eje] < (&C[b].x)[eje]; });
    int l = armar(i, m), r = armar(m, j); T[id].izq = l; T[id].der = r; return id;
}
static bool toca(V o, V d, float lejos) {
    int pila[64], s = 0; pila[s++] = 0; V iv = {1/d.x, 1/d.y, 1/d.z};
    while (s) { Nodo& k = T[pila[--s]];
        float x0 = (k.a.x-o.x)*iv.x, x1 = (k.b.x-o.x)*iv.x, y0 = (k.a.y-o.y)*iv.y, y1 = (k.b.y-o.y)*iv.y, z0 = (k.a.z-o.z)*iv.z, z1 = (k.b.z-o.z)*iv.z;
        float t0 = max({min(x0,x1), min(y0,y1), min(z0,z1), 0.f}), t1 = min({max(x0,x1), max(y0,y1), max(z0,z1), lejos}); if (t0 > t1) continue;
        if (k.izq >= 0) { pila[s++] = k.izq; pila[s++] = k.der; continue; }
        for (int q = k.ini; q < k.ini + k.n; q++) { V a = P[F[3*ord[q]]], e1 = P[F[3*ord[q]+1]] - a, e2 = P[F[3*ord[q]+2]] - a, h = cr(d, e2); float A = dt(e1, h); if (fabsf(A) < 1e-9f) continue; float f = 1/A; V w = o - a; float u = f*dt(w, h); if (u < 0 || u > 1) continue; V c = cr(w, e1); float v = f*dt(d, c); if (v < 0 || u + v > 1) continue; float t = f*dt(e2, c); if (t > 1e-3f && t < lejos) return true; }
    } return false;
}
int main(int c, char** v) {
    FILE* f = fopen(v[1], "rb"); int nv, nf, R = atoi(v[3]); if (fread(&nv, 4, 1, f) + fread(&nf, 4, 1, f) != 2) return 1; P.resize(nv); N.resize(nv); F.resize(3*nf);
    if (fread(P.data(), 12, nv, f) + fread(N.data(), 12, nv, f) + fread(F.data(), 12, nf, f) == 0) return 1; fclose(f);
    C.resize(nf); ord.resize(nf); for (int i = 0; i < nf; i++) { ord[i] = i; V a = P[F[3*i]], b = P[F[3*i+1]], d = P[F[3*i+2]]; C[i] = {a.x+b.x+d.x, a.y+b.y+d.y, a.z+b.z+d.z}; }
    armar(0, nf); vector<float> S(nv); int H = max(1u, thread::hardware_concurrency()); vector<thread> th;
    for (int h = 0; h < H; h++) th.emplace_back([&, h] { mt19937 g(h+1); uniform_real_distribution<float> U(0, 1);
        for (int i = h; i < nv; i += H) { V n = N[i]; V a = fabsf(n.x) < .7f ? V{1,0,0} : V{0,1,0}; V t = cr(n, a); float l = sqrtf(dt(t, t)); t = {t.x/l, t.y/l, t.z/l}; V b = cr(n, t); V o = {P[i].x+n.x*.12f, P[i].y+n.y*.12f, P[i].z+n.z*.12f}; float s = 0;
            for (int r = 0; r < R; r++) { float u = (r + U(g))/R, p = U(g)*6.28318f, q = sqrtf(u), w = sqrtf(1-u); V d = {t.x*q*cosf(p)+b.x*q*sinf(p)+n.x*w, t.y*q*cosf(p)+b.y*q*sinf(p)+n.y*w, t.z*q*cosf(p)+b.z*q*sinf(p)+n.z*w}; if (!toca(o, d, 70)) s += d.y < -0.05f ? 0.55f : 1.f; }
            S[i] = s / R; } });
    for (auto& t : th) t.join(); f = fopen(v[2], "wb"); fwrite(S.data(), 4, nv, f); fclose(f);
}
