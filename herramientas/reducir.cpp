// Reduce una malla con textura (de Meshy AI) sin romperla ni correr la textura.
//
// Colapso de aristas "medio" (un vértice se va al otro, nunca se inventan posiciones) guiado
// por el error cuadrático (Garland-Heckbert). Las coordenadas de textura no se promedian: cada
// esquina de triángulo conserva el UV exacto de un vértice original ("wedge"), así la textura
// queda igual de nítida. Se respetan las costuras de la textura y los bordes, y no se permite
// dar vuelta triángulos (ni en 3D ni en la textura), así no aparecen agujeros.
//
// Compilar:  g++ -O2 -o herramientas/reducir herramientas/reducir.cpp
// Uso:       reducir entrada.bin salida.bin triangulos_objetivo [sinuv]
// entrada:   uint32 nv, uint32 nf, nv*3 float (pos), nv*2 float (uv), nf*3 uint32
// salida:    igual (solo los vértices usados)
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <cmath>
#include <vector>
#include <queue>
#include <unordered_map>
#include <algorithm>
using namespace std;

struct Q { double a[10]; Q() { memset(a, 0, sizeof a); }
    void plano(double nx, double ny, double nz, double d, double w) {
        double p[4] = {nx, ny, nz, d}; int k = 0;
        for (int i = 0; i < 4; i++) for (int j = i; j < 4; j++) a[k++] += w * p[i] * p[j];
    }
    void suma(const Q& o) { for (int i = 0; i < 10; i++) a[i] += o.a[i]; }
    double err(double x, double y, double z) const {
        return a[0]*x*x + 2*a[1]*x*y + 2*a[2]*x*z + 2*a[3]*x + a[4]*y*y + 2*a[5]*y*z + 2*a[6]*y
             + a[7]*z*z + 2*a[8]*z + a[9];
    }
};

int nv, nf;
vector<float> P, UV;            // por wedge (vértice original)
vector<int> posDe;              // wedge -> posición soldada
vector<double> X;               // posición soldada
vector<int> Fw, Fp;             // por cara: 3 wedges y 3 posiciones
vector<char> viva;
vector<vector<int>> caras;      // posición -> caras (puede tener muertas)
vector<Q> q;
vector<int> ver;                // versión por posición
vector<char> fija, muerta;
bool sinUV = false;             // sin cuidar la textura (para las versiones livianas, que llevan otra)

static void cruz(const double* a, const double* b, double* c) {
    c[0] = a[1]*b[2]-a[2]*b[1]; c[1] = a[2]*b[0]-a[0]*b[2]; c[2] = a[0]*b[1]-a[1]*b[0];
}
static void normalCara(int f, const int* pp, double* n) {
    const double *a = &X[3*pp[0]], *b = &X[3*pp[1]], *c = &X[3*pp[2]];
    double u[3] = {b[0]-a[0], b[1]-a[1], b[2]-a[2]}, v[3] = {c[0]-a[0], c[1]-a[1], c[2]-a[2]};
    cruz(u, v, n);
}
static double areaUV(int w0, int w1, int w2) {
    return (UV[2*w1]-UV[2*w0])*(UV[2*w2+1]-UV[2*w0+1]) - (UV[2*w2]-UV[2*w0])*(UV[2*w1+1]-UV[2*w0+1]);
}

struct Cand { double c; int u, v, vu, vv; bool operator<(const Cand& o) const { return c > o.c; } };
priority_queue<Cand> heap;

static void limpiar(int p) {
    auto& L = caras[p]; vector<int> n; n.reserve(L.size());
    for (int f : L) if (viva[f]) { bool tiene = false; for (int k = 0; k < 3; k++) if (Fp[3*f+k] == p) tiene = true; if (tiene) n.push_back(f); }
    sort(n.begin(), n.end()); n.erase(unique(n.begin(), n.end()), n.end()); L.swap(n);
}
static void vecinos(int p, vector<int>& out) {
    out.clear();
    for (int f : caras[p]) if (viva[f]) for (int k = 0; k < 3; k++) { int o = Fp[3*f+k]; if (o != p) out.push_back(o); }
    sort(out.begin(), out.end()); out.erase(unique(out.begin(), out.end()), out.end());
}
static double costo(int u, int v) {
    Q s = q[u]; s.suma(q[v]); return s.err(X[3*v], X[3*v+1], X[3*v+2]);
}
static void empujar(int u, int v) {
    if (fija[u] || muerta[u] || muerta[v]) return;
    heap.push({costo(u, v), u, v, ver[u], ver[v]});
}

// ¿se puede llevar u a v? Devuelve en mapa los wedges de u -> wedges de v
static bool valido(int u, int v, vector<pair<int,int>>& mapa) {
    mapa.clear();
    vector<int> comunes, nu, nvv;
    vecinos(u, nu); vecinos(v, nvv);
    set_intersection(nu.begin(), nu.end(), nvv.begin(), nvv.end(), back_inserter(comunes));
    // caras con la arista u-v y su tercer vértice
    vector<int> terceros; int compartidas = 0;
    for (int f : caras[u]) if (viva[f]) {
        int ku = -1, kv = -1;
        for (int k = 0; k < 3; k++) { if (Fp[3*f+k] == u) ku = k; if (Fp[3*f+k] == v) kv = k; }
        if (kv < 0) continue;
        compartidas++;
        terceros.push_back(Fp[3*f + (3 - ku - kv)]);
        int wu = Fw[3*f+ku], wv = Fw[3*f+kv]; bool ya = false;
        for (auto& m : mapa) if (m.first == wu) { ya = true; if (m.second != wv) return false; }
        if (!ya) mapa.push_back({wu, wv});
    }
    if (compartidas == 0 || compartidas > 2) return false;
    sort(terceros.begin(), terceros.end());
    if (comunes.size() != terceros.size() || !equal(comunes.begin(), comunes.end(), terceros.begin())) return false;
    // cada wedge de u tiene que tener a dónde ir, y las caras que quedan no se dan vuelta
    for (int f : caras[u]) if (viva[f]) {
        int ku = -1; bool conV = false;
        for (int k = 0; k < 3; k++) { if (Fp[3*f+k] == u) ku = k; if (Fp[3*f+k] == v) conV = true; }
        if (conV) continue;
        int wu = Fw[3*f+ku], wv = -1;
        for (auto& m : mapa) if (m.first == wu) wv = m.second;
        if (wv < 0) return false;
        int pp[3] = {Fp[3*f], Fp[3*f+1], Fp[3*f+2]}; double n0[3], n1[3];
        normalCara(f, pp, n0); pp[ku] = v; normalCara(f, pp, n1);
        double l0 = sqrt(n0[0]*n0[0]+n0[1]*n0[1]+n0[2]*n0[2]), l1 = sqrt(n1[0]*n1[0]+n1[1]*n1[1]+n1[2]*n1[2]);
        if (l1 < 1e-14) return false;
        if (l0 > 1e-14 && (n0[0]*n1[0]+n0[1]*n1[1]+n0[2]*n1[2]) / (l0*l1) < 0.3) return false;
        if (sinUV) continue;
        // en la textura: no darse vuelta ni aplastarse
        int ww[3] = {Fw[3*f], Fw[3*f+1], Fw[3*f+2]};
        double a0 = areaUV(ww[0], ww[1], ww[2]); ww[ku] = wv; double a1 = areaUV(ww[0], ww[1], ww[2]);
        if (a0 * a1 <= 0 && fabs(a0) > 1e-12) return false;
        if (fabs(a1) < 1e-11) return false;
    }
    return true;
}

int main(int argc, char** argv) {
    if (argc < 4) { fprintf(stderr, "uso: reducir entrada.bin salida.bin triangulos\n"); return 1; }
    sinUV = argc > 4;
    FILE* fi = fopen(argv[1], "rb"); int objetivo = atoi(argv[3]);
    fread(&nv, 4, 1, fi); fread(&nf, 4, 1, fi);
    P.resize(3*nv); UV.resize(2*nv); vector<unsigned> F(3*nf);
    fread(P.data(), 4, 3*nv, fi); fread(UV.data(), 4, 2*nv, fi); fread(F.data(), 4, 3*nf, fi); fclose(fi);
    // soldar posiciones iguales
    unordered_map<unsigned long long, int> h; h.reserve(nv*2);
    posDe.resize(nv);
    for (int i = 0; i < nv; i++) {
        unsigned a, b, c; memcpy(&a, &P[3*i], 4); memcpy(&b, &P[3*i+1], 4); memcpy(&c, &P[3*i+2], 4);
        unsigned long long k = ((unsigned long long)a * 0x9E3779B97F4A7C15ULL) ^ ((unsigned long long)b * 0xC2B2AE3D27D4EB4FULL) ^ ((unsigned long long)c * 0x165667B19E3779F9ULL);
        // (con colisión de hash se compara de verdad)
        auto it = h.find(k);
        while (it != h.end()) {
            int j = it->second;
            if (P[3*j] == P[3*i] && P[3*j+1] == P[3*i+1] && P[3*j+2] == P[3*i+2]) break;
            k++; it = h.find(k);
        }
        if (it == h.end()) { int id = X.size() / 3; h[k] = i; X.push_back(P[3*i]); X.push_back(P[3*i+1]); X.push_back(P[3*i+2]); posDe[i] = id; }
        else posDe[i] = posDe[it->second];
    }
    int np = X.size() / 3;
    Fw.resize(3*nf); Fp.resize(3*nf); viva.assign(nf, 1);
    caras.assign(np, {}); q.assign(np, Q()); ver.assign(np, 0); fija.assign(np, 0); muerta.assign(np, 0);
    int vivas = 0;
    for (int f = 0; f < nf; f++) {
        for (int k = 0; k < 3; k++) { Fw[3*f+k] = F[3*f+k]; Fp[3*f+k] = posDe[F[3*f+k]]; }
        if (Fp[3*f] == Fp[3*f+1] || Fp[3*f+1] == Fp[3*f+2] || Fp[3*f] == Fp[3*f+2]) { viva[f] = 0; continue; }
        vivas++;
        for (int k = 0; k < 3; k++) caras[Fp[3*f+k]].push_back(f);
        int pp[3] = {Fp[3*f], Fp[3*f+1], Fp[3*f+2]}; double n[3]; normalCara(f, pp, n);
        double l = sqrt(n[0]*n[0]+n[1]*n[1]+n[2]*n[2]); if (l < 1e-20) continue;
        double area = l / 2; n[0] /= l; n[1] /= l; n[2] /= l;
        double d = -(n[0]*X[3*pp[0]] + n[1]*X[3*pp[0]+1] + n[2]*X[3*pp[0]+2]);
        for (int k = 0; k < 3; k++) q[pp[k]].plano(n[0], n[1], n[2], d, area);
    }
    // aristas: bordes, costuras de la textura y no-manifold
    {
        unordered_map<unsigned long long, vector<int>> aristas; aristas.reserve(nf*3);
        for (int f = 0; f < nf; f++) if (viva[f]) for (int k = 0; k < 3; k++) {
            int a = Fp[3*f+k], b = Fp[3*f+(k+1)%3]; if (a > b) swap(a, b);
            aristas[((unsigned long long)a << 32) | b].push_back(f);
        }
        double escala = 0; for (int f = 0; f < nf; f++) if (viva[f]) { int pp[3] = {Fp[3*f], Fp[3*f+1], Fp[3*f+2]}; double n[3]; normalCara(f, pp, n); escala += sqrt(n[0]*n[0]+n[1]*n[1]+n[2]*n[2]) / 2; }
        escala /= max(1, vivas);       // área media de una cara
        for (auto& e : aristas) {
            int a = e.first >> 32, b = e.first & 0xffffffff; auto& L = e.second;
            double w = 0;
            if (L.size() > 2) { fija[a] = fija[b] = 1; continue; }
            if (L.size() == 1) w = 50;                 // borde
            else {                                     // costura: los wedges no coinciden
                auto wd = [&](int f, int p) { for (int k = 0; k < 3; k++) if (Fp[3*f+k] == p) return Fw[3*f+k]; return -1; };
                if (wd(L[0], a) != wd(L[1], a) || wd(L[0], b) != wd(L[1], b)) w = 20;
            }
            if (w == 0) continue;
            const double *A = &X[3*a], *B = &X[3*b];
            double ed[3] = {B[0]-A[0], B[1]-A[1], B[2]-A[2]};
            for (int f : L) {
                int pp[3] = {Fp[3*f], Fp[3*f+1], Fp[3*f+2]}; double n[3]; normalCara(f, pp, n);
                double m[3]; cruz(ed, n, m); double l = sqrt(m[0]*m[0]+m[1]*m[1]+m[2]*m[2]); if (l < 1e-20) continue;
                m[0] /= l; m[1] /= l; m[2] /= l; double d = -(m[0]*A[0]+m[1]*A[1]+m[2]*A[2]);
                q[a].plano(m[0], m[1], m[2], d, w * escala); q[b].plano(m[0], m[1], m[2], d, w * escala);
            }
        }
    }
    for (int p = 0; p < np; p++) limpiar(p);
    vector<int> nb;
    for (int p = 0; p < np; p++) { vecinos(p, nb); for (int o : nb) empujar(p, o); }
    vector<pair<int,int>> mapa;
    long iter = 0;
    while (vivas > objetivo && !heap.empty()) {
        Cand c = heap.top(); heap.pop();
        int u = c.u, v = c.v;
        if (muerta[u] || muerta[v] || c.vu != ver[u] || c.vv != ver[v]) continue;
        if (!valido(u, v, mapa)) continue;
        for (int f : caras[u]) if (viva[f]) {
            int ku = -1; bool conV = false;
            for (int k = 0; k < 3; k++) { if (Fp[3*f+k] == u) ku = k; if (Fp[3*f+k] == v) conV = true; }
            if (conV) { viva[f] = 0; vivas--; continue; }
            int wu = Fw[3*f+ku]; for (auto& m : mapa) if (m.first == wu) Fw[3*f+ku] = m.second;
            Fp[3*f+ku] = v; caras[v].push_back(f);
        }
        muerta[u] = 1; caras[u].clear(); q[v].suma(q[u]);
        limpiar(v); ver[v]++;
        vecinos(v, nb);
        for (int o : nb) { ver[o]++; }
        for (int o : nb) {
            empujar(v, o); empujar(o, v);
            vector<int> n2; vecinos(o, n2); for (int t : n2) if (t != v) { empujar(o, t); }
        }
        if (++iter % 200000 == 0) fprintf(stderr, "  %d caras\n", vivas);
    }
    // salida: solo los wedges usados
    vector<int> nuevo(nv, -1); vector<int> orden;
    vector<unsigned> G;
    for (int f = 0; f < nf; f++) if (viva[f]) for (int k = 0; k < 3; k++) {
        int w = Fw[3*f+k]; if (nuevo[w] < 0) { nuevo[w] = orden.size(); orden.push_back(w); } G.push_back(nuevo[w]);
    }
    FILE* fo = fopen(argv[2], "wb"); unsigned n1 = orden.size(), n2 = G.size() / 3;
    fwrite(&n1, 4, 1, fo); fwrite(&n2, 4, 1, fo);
    // posición del wedge: la de su posición soldada (es la original: nunca se mueven)
    for (int w : orden) { float p[3] = {(float)X[3*posDe[w]], (float)X[3*posDe[w]+1], (float)X[3*posDe[w]+2]}; fwrite(p, 4, 3, fo); }
    for (int w : orden) fwrite(&UV[2*w], 4, 2, fo);
    fwrite(G.data(), 4, G.size(), fo); fclose(fo);
    fprintf(stderr, "reducir: %d -> %u caras, %u vértices\n", nf, n2, n1);
    return 0;
}
