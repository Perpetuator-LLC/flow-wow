<#
  Flow's path lab: tries ways of turning walked trails into clean paths, offline,
  on your own saved data, and draws the result so it can be judged by eye.

    powershell -ExecutionPolicy Bypass -File tools\path-lab.ps1
    powershell -ExecutionPolicy Bypass -File tools\path-lab.ps1 -Center "-1500,-500" -Size 3000

  It reads Flow's SavedVariables (the trail network, ns.db.nav.graphs, and the
  walks kept from 0.35.630 on, ns.db.nav.walks) and the places Flow knows
  (NPCs it learned, the steps and flight masters in the last diagnostics
  export). Then, the way a picture is cleaned up:

    1. thicken: every track is drawn as a band -Radius yards wide each side, so
       tracks walked side by side become one road;
    2. fill: holes in a road smaller than -Hole square yards are filled (a road
       walked on both sides of a tree is one road);
    3. thin: the roads are worn down to their middle line (Zhang-Suen
       thinning), one cell wide;
    4. graph: the middle lines become joins between forks and ends;
    5. prune: dead ends shorter than -Spur yards go (wandering off to a mob);
    6. keep: only the joins on the shortest way between two places Flow knows
       (quest givers, vendors, flight masters, steps) no more than -Pair yards
       apart, or walked -Busy times or more. Ways that merely connect, but that
       no trip between two places would take, go.

  This is the same recipe, with the same numbers, as the game's own
  (Modules\Nav\PathClean.lua, 0.35.634): change one, try it here, then carry
  the better numbers over. Its input is the same too: the trail network and
  the walks, outdoors only (-Source network or walks for just one).

  It prints how many points and joins each stage leaves and writes a picture
  (-Out, default %TEMP%\flow-pathlab.png): the trails as they are, the middle
  lines after pruning, what's kept here, and what the game itself made
  (ns.db.nav.clean, after it has run and you reloaded); places in red.
#>
param(
    [int]$Cont = 1,
    [string]$Source = "both",      # both (as the game), network, walks
    [string]$Center = "",          # "x,y" in world yards (Flow's wx, wy); default: where the most points are
    [double]$Size = 4000,          # yards across the picture
    [double]$Cell = 4,             # yards per grid cell (PC.CELL)
    [double]$Radius = 8,           # thicken: yards each side of a track (PC.RADIUS)
    [double]$Hole = 2500,          # fill holes smaller than this, square yards (PC.HOLE)
    [double]$Spur = 20,            # prune dead ends shorter than this, yards (PC.SPUR)
    [double]$Busy = 6,             # keep joins walked at least this often, places or not (PC.BUSY)
    [double]$Reach = 80,           # a place this close to a road is on it (PC.REACH)
    [double]$Pair = 1500,          # places this near each other are joined by their shortest way (PC.PAIR)
    [int]$Px = 900,                # picture size per panel
    [string]$Out = "$env:TEMP\flow-pathlab.png",
    [string]$File = ""
)
$ErrorActionPreference = "Stop"
. "$PSScriptRoot\Common.ps1"
Add-Type -AssemblyName System.Drawing
if (-not $File) {
    $wow = Find-WowDir
    $acct = Find-WowAccount $wow
    $File = Join-Path $wow "WTF\Account\$acct\SavedVariables\Flow.lua"
}
$diag = Join-Path $env:TEMP "flow-pathlab-diag.txt"
& powershell -ExecutionPolicy Bypass -File "$PSScriptRoot\read-diag.ps1" | Out-File -Encoding utf8 $diag

Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @"
using System; using System.Collections.Generic; using System.Globalization; using System.Drawing; using System.Linq; using System.Text.RegularExpressions;
public static class PathLab {
  // ---- a small reader for the saved Lua table ----
  static string s; static int p;
  static void Ws(){ while(p<s.Length){ char c=s[p]; if(c==' '||c=='\t'||c=='\r'||c=='\n'||c==','||c==';') p++; else if(c=='-'&&p+1<s.Length&&s[p+1]=='-'){ while(p<s.Length&&s[p]!='\n') p++; } else break; } }
  static object Val(){ Ws(); char c=s[p];
    if(c=='{') return Tab();
    if(c=='"'){ p++; var sb=new System.Text.StringBuilder(); while(s[p]!='"'){ if(s[p]=='\\'){p++; char e=s[p]; sb.Append(e=='n'?'\n':e);} else sb.Append(s[p]); p++; } p++; return sb.ToString(); }
    if(string.CompareOrdinal(s,p,"true",0,4)==0){p+=4; return true;}
    if(string.CompareOrdinal(s,p,"false",0,5)==0){p+=5; return false;}
    if(string.CompareOrdinal(s,p,"nil",0,3)==0){p+=3; return null;}
    int st=p; while(p<s.Length && "0123456789.-+eE".IndexOf(s[p])>=0) p++; return double.Parse(s.Substring(st,p-st), CultureInfo.InvariantCulture); }
  static Dictionary<object,object> Tab(){ p++; var t=new Dictionary<object,object>(); double n=1;
    while(true){ Ws(); if(s[p]=='}'){p++; return t;}
      if(s[p]=='['){ p++; var k=Val(); Ws(); p++; Ws(); p++; var v=Val(); if(v!=null) t[k]=v; }
      else { var v=Val(); if(v!=null) t[n]=v; n++; } } }
  static Dictionary<object,object> Section(string text, string key){
    int i = text.IndexOf("[\"" + key + "\"] = {"); if(i<0) return null; s=text; p=text.IndexOf('{', i); return Tab(); }
  static Dictionary<object,object> T(Dictionary<object,object> t, object k){ object v; return (t!=null && t.TryGetValue(k, out v)) ? v as Dictionary<object,object> : null; }
  static double D(Dictionary<object,object> t, object k, double def){ object v; return (t!=null && t.TryGetValue(k, out v) && v is double) ? (double)v : def; }

  // ---- the data: segments (ax, ay, bx, by, walked) and places ----
  public class Seg { public double ax, ay, bx, by, w; }
  public static List<Seg> segs = new List<Seg>();
  public static List<double[]> places = new List<double[]>();
  public static List<string> log = new List<string>();

  public static void LoadNetwork(string text, int cont){
    var graphs = Section(text, "graphs");
    var g = T(graphs, (double)cont) ?? T(graphs, cont.ToString());
    var xs = T(g,"x"); var ys = T(g,"y"); var adj = T(g,"adj"); var w = T(g,"w"); var ind = T(g,"indoor"); int n0 = segs.Count;
    foreach(var kv in adj){ double a=(double)kv.Key; var list = kv.Value as Dictionary<object,object>; if(list==null) continue;
      foreach(var bv in list.Values){ double b=(double)bv; if(a<b && xs.ContainsKey(a) && xs.ContainsKey(b) && !(ind!=null && (ind.ContainsKey(a) || ind.ContainsKey(b))))   // (outdoors only, as the game)
        segs.Add(new Seg{ ax=(double)xs[a], ay=(double)ys[a], bx=(double)xs[b], by=(double)ys[b], w=Math.Min(D(w,a,1),D(w,b,1)) }); } }
    log.Add(string.Format("network: {0} points, {1} outdoor joins", xs.Count, segs.Count - n0));
  }
  // What the game made (ns.db.nav.clean[cont].e = { { pts = { x, y, ... }, keep } }).
  public static List<Tuple<double[],bool>> gameClean = new List<Tuple<double[],bool>>();
  public static void LoadClean(string text, int cont){
    // (Another table may be called "clean" too: the one whose continents hold joins.)
    Dictionary<object,object> c = null; int from = 0;
    while(c == null){ int i = text.IndexOf("[\"clean\"] = {", from); if(i<0) break; s=text; p=text.IndexOf('{', i); var all = Tab();
      var cc = T(all, (double)cont) ?? T(all, cont.ToString()); if(T(cc, "e") != null) c = cc; from = i + 1; }
    var e = T(c, "e");
    if(e==null){ log.Add("the game's clean paths: none saved yet"); return; }
    foreach(var v in e.Values){ var j = v as Dictionary<object,object>; var pts = T(j, "pts"); if(pts==null) continue;
      var arr = new double[pts.Count]; for(int i=0;i<pts.Count;i++) arr[i]=D(pts,(double)(i+1),0); object k; bool keep = j.TryGetValue("keep", out k) && k is bool && (bool)k;
      gameClean.Add(Tuple.Create(arr, keep)); }
    var st = T(c, "stats");
    log.Add(string.Format("the game's clean paths: {0} joins, {1:N0} yd, {2:N0} yd kept between {3} places on a path", gameClean.Count, D(st,"yards",0), D(st,"kept",0), D(st,"onRoad",0)));
  }
  const string CODES ="0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz!#$%&()*+,-./;<=>?@[]^_`{|}";
  public static void LoadWalks(string text, int cont){
    var walks = Section(text, "walks");
    var c = T(walks, (double)cont) ?? T(walks, cont.ToString());
    var tracks = T(c, "tracks"); int n=0, k=0;
    if(tracks==null){ log.Add("walks: none kept yet on this continent"); return; }
    int range = (CODES.Length-1)/2;
    foreach(var tv in tracks.Values){ var t = tv as Dictionary<object,object>; object so; if(t==null || !t.TryGetValue("s", out so)) continue;
      var str = (string)so; var m = Regex.Match(str, @"^(-?\d+),(-?\d+):(.*)$"); if(!m.Success) continue; k++;
      double x=double.Parse(m.Groups[1].Value), y=double.Parse(m.Groups[2].Value); string rest=m.Groups[3].Value; bool indoor=false;
      for(int i=0;i<rest.Length;){ if(rest[i]=='\''){ indoor=!indoor; i++; continue; } if(rest[i]=='~' || rest[i]==':'){ i+=3; continue; } if(i+1>=rest.Length) break;   // (a place's name, a time: 26.53.170)
        double nx = x + CODES.IndexOf(rest[i]) - range, ny = y + CODES.IndexOf(rest[i+1]) - range; i+=2;
        if(!indoor && (nx!=x || ny!=y)) segs.Add(new Seg{ ax=x, ay=y, bx=nx, by=ny, w=1 }); x=nx; y=ny; n++; } }
    log.Add(string.Format("walks: {0} tracks, {1} steps", k, n));
  }
  // Places: Flow's learned NPCs (map-relative: placed by a fit from the export's own map->world pairs), the steps and flight masters.
  public static void LoadPlaces(string text, string diag, int cont){
    var fits = new Dictionary<int, List<double[]>>();
    foreach(var line in diag.Split('\n')){
      if(!line.StartsWith("E^")) continue;
      var f = new Dictionary<string,string>(); foreach(var part in line.Trim().Split('^')){ int e=part.IndexOf('='); if(e>0) f[part.Substring(0,e)]=part.Substring(e+1); }
      string cs, wxs, wys; if(!(f.TryGetValue("cont", out cs) && f.TryGetValue("wx", out wxs) && f.TryGetValue("wy", out wys))) continue;
      if(cs != cont.ToString()) continue;
      double wx=double.Parse(wxs, CultureInfo.InvariantCulture), wy=double.Parse(wys, CultureInfo.InvariantCulture);
      if(line.StartsWith("E^goal") || line.StartsWith("E^fm") || line.StartsWith("E^flight")) places.Add(new[]{ wx, wy });
      string ms, xs, ys; if(f.TryGetValue("map", out ms) && f.TryGetValue("x", out xs) && f.TryGetValue("y", out ys)){
        int map; if(!int.TryParse(ms, out map)) continue;
        if(!fits.ContainsKey(map)) fits[map] = new List<double[]>();
        fits[map].Add(new[]{ double.Parse(xs, CultureInfo.InvariantCulture)/100, double.Parse(ys, CultureInfo.InvariantCulture)/100, wx, wy }); } }
    // Per map: wx = a + b*y, wy = c + d*x (a map's x runs west to east, y north to south).
    var fit = new Dictionary<int, double[]>();
    foreach(var kv in fits){ var L = kv.Value; if(L.Count<2) continue;
      double[] ab = Line(L.Select(q=>q[1]).ToArray(), L.Select(q=>q[2]).ToArray()), cd = Line(L.Select(q=>q[0]).ToArray(), L.Select(q=>q[3]).ToArray());
      if(ab!=null && cd!=null) fit[kv.Key] = new[]{ ab[0], ab[1], cd[0], cd[1] }; }
    var pl = Section(text, "places"); int npc=0;
    if(pl!=null) foreach(var v in pl.Values){ var t = v as Dictionary<object,object>; if(t==null) continue;
      int map=(int)D(t,"map",-1); double[] k; if(!fit.TryGetValue(map, out k)) continue;
      places.Add(new[]{ k[0]+k[1]*D(t,"y",0), k[2]+k[3]*D(t,"x",0) }); npc++; }
    log.Add(string.Format("places: {0} ({1} learned NPCs on {2} map(s) Flow could place)", places.Count, npc, fit.Count));
  }
  static double[] Line(double[] u, double[] v){ int n=u.Length; double mu=u.Average(), mv=v.Average(), su=0, suv=0;
    for(int i=0;i<n;i++){ su+=(u[i]-mu)*(u[i]-mu); suv+=(u[i]-mu)*(v[i]-mv); } if(su<1e-9) return null; double b=suv/su; return new[]{ mv-b*mu, b }; }

  // ---- the grid ----
  static int W, H; static double x0, y0, cell;     // world x runs down the picture (north up), world y runs right to left
  static int Gi(double wx){ return (int)Math.Floor((x0 - wx) / cell); }       // row (north at the top)
  static int Gj(double wy){ return (int)Math.Floor((y0 - wy) / cell); }       // column (west at the left)
  static double Wx(int i){ return x0 - (i + 0.5) * cell; }
  static double Wy(int j){ return y0 - (j + 0.5) * cell; }
  static int At(int i, int j){ return (i<0||j<0||i>=H||j>=W) ? 0 : skel[i*W+j]; }

  public class Edge { public int a, b; public List<int> path; public double len, w; public bool keep; public bool gone; }
  public static List<Edge> edges; public static Dictionary<int,int> nodeAt; public static List<int> nodes;
  public static byte[] band, skel; public static float[] walkedGrid;

  public static string Run(double cx, double cy, double size, double cellYd, double radius, double hole, double spur, double busy, double reach, double pair, string outPath, int px){
    cell = cellYd; x0 = cx + size/2; y0 = cy + size/2; W = H = (int)Math.Ceiling(size / cell);
    band = new byte[W*H]; walkedGrid = new float[W*H];
    int r = (int)Math.Ceiling(radius / cell);
    // 1. thicken
    foreach(var sg in segs){
      double len = Math.Sqrt((sg.bx-sg.ax)*(sg.bx-sg.ax)+(sg.by-sg.ay)*(sg.by-sg.ay)); int steps = Math.Max(1,(int)(len/(cell*0.5)));
      for(int k=0;k<=steps;k++){ double t=(double)k/steps; int ci=Gi(sg.ax+(sg.bx-sg.ax)*t), cj=Gj(sg.ay+(sg.by-sg.ay)*t);
        for(int di=-r;di<=r;di++) for(int dj=-r;dj<=r;dj++){ if(di*di+dj*dj>r*r) continue; int ii=ci+di, jj=cj+dj; if(ii<0||jj<0||ii>=H||jj>=W) continue;
          int q=ii*W+jj; band[q]=1; if(sg.w>walkedGrid[q]) walkedGrid[q]=(float)sg.w; } } }
    int bandCells = band.Count(b=>b==1);
    // 2. fill small holes (background regions not reaching the edge, under `hole` square yards)
    var seen = new bool[W*H]; int filled=0; var stack = new Stack<int>(); var comp = new List<int>();
    for(int q0=0;q0<W*H;q0++){ if(band[q0]==1||seen[q0]) continue; comp.Clear(); bool edge=false; stack.Push(q0); seen[q0]=true;
      while(stack.Count>0){ int q=stack.Pop(); comp.Add(q); int i=q/W, j=q%W; if(i==0||j==0||i==H-1||j==W-1) edge=true;
        if(comp.Count*cell*cell>hole && edge) { }
        int[] nb = { q-W, q+W, (j>0)?q-1:-1, (j<W-1)?q+1:-1 };
        foreach(int n in nb){ if(n<0||n>=W*H||band[n]==1||seen[n]) continue; seen[n]=true; stack.Push(n); } }
      if(!edge && comp.Count*cell*cell <= hole){ foreach(int q in comp) band[q]=1; filled+=comp.Count; } }
    // 3. thin (Zhang-Suen)
    skel = (byte[])band.Clone(); bool changed=true; var del=new List<int>();
    while(changed){ changed=false;
      for(int pass=0;pass<2;pass++){ del.Clear();
        for(int i=1;i<H-1;i++) for(int j=1;j<W-1;j++){ int q=i*W+j; if(skel[q]==0) continue;
          int p2=skel[q-W],p3=skel[q-W+1],p4=skel[q+1],p5=skel[q+W+1],p6=skel[q+W],p7=skel[q+W-1],p8=skel[q-1],p9=skel[q-W-1];
          int B=p2+p3+p4+p5+p6+p7+p8+p9; if(B<2||B>6) continue;
          int A=(p2==0&&p3==1?1:0)+(p3==0&&p4==1?1:0)+(p4==0&&p5==1?1:0)+(p5==0&&p6==1?1:0)+(p6==0&&p7==1?1:0)+(p7==0&&p8==1?1:0)+(p8==0&&p9==1?1:0)+(p9==0&&p2==1?1:0);
          if(A!=1) continue;
          if(pass==0){ if(p2*p4*p6!=0||p4*p6*p8!=0) continue; } else { if(p2*p4*p8!=0||p2*p6*p8!=0) continue; }
          del.Add(q); }
        foreach(int q in del) skel[q]=0; if(del.Count>0) changed=true; } }
    int skelCells = skel.Count(b=>b==1);
    // 4. graph: nodes where the line forks or ends; joins traced between them
    Func<int,List<int>> nbrs = q => { var L=new List<int>(); int i=q/W, j=q%W; for(int di=-1;di<=1;di++) for(int dj=-1;dj<=1;dj++){ if(di==0&&dj==0) continue; int ii=i+di, jj=j+dj; if(ii<0||jj<0||ii>=H||jj>=W) continue; if(skel[ii*W+jj]==1) L.Add(ii*W+jj); } return L; };
    nodeAt = new Dictionary<int,int>(); nodes = new List<int>();
    Func<int,int> crossings = q => { int i=q/W, j=q%W; int[] di={-1,-1,0,1,1,1,0,-1}, dj={0,1,1,1,0,-1,-1,-1}; int n=0; for(int k=0;k<8;k++){ int a=At(i+di[k],j+dj[k]), b=At(i+di[(k+1)%8],j+dj[(k+1)%8]); if(a==0&&b==1) n++; } return n; };
    // Touching fork pixels are one fork.
    var isNode = new bool[W*H];
    for(int q=0;q<W*H;q++){ if(skel[q]==1 && crossings(q)!=2) isNode[q]=true; }
    for(int q=0;q<W*H;q++){ if(!isNode[q] || nodeAt.ContainsKey(q)) continue; int id=nodes.Count; nodes.Add(q); var st=new Stack<int>(); st.Push(q); nodeAt[q]=id;
      while(st.Count>0){ int u=st.Pop(); foreach(int n in nbrs(u)) if(isNode[n] && !nodeAt.ContainsKey(n)){ nodeAt[n]=id; st.Push(n); } } }
    edges = new List<Edge>(); var visited = new bool[W*H]; var direct = new HashSet<long>();
    Func<int,int,double> step = (a,b) => (Math.Abs(a/W-b/W)+Math.Abs(a%W-b%W)==2 ? 1.4142 : 1)*cell;
    foreach(var kvp in nodeAt.ToList()){ int q=kvp.Key, from=kvp.Value;
      foreach(int n0 in nbrs(q)){
        if(isNode[n0]){ int to=nodeAt[n0]; if(to!=from){ long k=(long)Math.Min(from,to)*1000000+Math.Max(from,to); if(direct.Add(k)) edges.Add(new Edge{ a=from, b=to, path=new List<int>{q,n0}, len=step(q,n0), w=walkedGrid[n0] }); } continue; }
        if(visited[n0]) continue;
        var path = new List<int>{ q, n0 }; visited[n0]=true; int prev=q, cur=n0; double len=step(q,n0), wsum=walkedGrid[n0]; int end=-1;
        while(true){ int next=-1, nodeNext=-1;
          foreach(int n in nbrs(cur)){ if(n==prev) continue; if(isNode[n]){ if(nodeAt[n]!=from || path.Count>3) nodeNext=n; } else if(!visited[n] && next<0) next=n; }
          if(nodeNext>=0){ path.Add(nodeNext); len+=step(cur,nodeNext); end=nodeAt[nodeNext]; break; }
          if(next<0) break;
          visited[next]=true; path.Add(next); len+=step(cur,next); wsum+=walkedGrid[next]; prev=cur; cur=next; }
        if(end<0){ end=nodes.Count; nodes.Add(cur); nodeAt[cur]=end; }
        edges.Add(new Edge{ a=from, b=end, path=path, len=len, w=wsum/Math.Max(1,path.Count-1) }); } }
    int edges0 = edges.Count;
    // 5. prune short dead ends, a few rounds
    var deg = new int[nodes.Count]; Action recount = () => { Array.Clear(deg,0,deg.Length); foreach(var e in edges) if(!e.gone){ deg[e.a]++; deg[e.b]++; } };
    int pruned=0; for(int round=0;round<4;round++){ recount(); bool any=false;
      foreach(var e in edges){ if(e.gone) continue; if((deg[e.a]==1||deg[e.b]==1) && !(deg[e.a]==1&&deg[e.b]==1&&e.len>=spur) && e.len<spur){ e.gone=true; pruned++; any=true; } }
      if(!any) break; }
    // 6. keep: the shortest ways between places (well-walked joins count a little shorter), and busy joins
    recount();
    var adjL = new List<int>[nodes.Count]; for(int k=0;k<nodes.Count;k++) adjL[k]=new List<int>();
    for(int k=0;k<edges.Count;k++){ var e=edges[k]; if(e.gone) continue; adjL[e.a].Add(k); adjL[e.b].Add(k); }
    Func<Edge,double> cost = e => e.len * (1.0 - 0.25*Math.Min(1.0, Math.Log(Math.Max(1,e.w))/Math.Log(10)));
    var placeNode = new List<int>(); int inside=0;
    foreach(var pl in places){ int ci=Gi(pl[0]), cj=Gj(pl[1]); if(ci<0||cj<0||ci>=H||cj>=W) continue; inside++;
      int best=-1; double bd=reach;
      for(int k=0;k<nodes.Count;k++){ if(deg[k]==0) continue; int q=nodes[k]; double d=Math.Sqrt(Math.Pow(Wx(q/W)-pl[0],2)+Math.Pow(Wy(q%W)-pl[1],2)); if(d<bd){ bd=d; best=k; } }
      // (or the nearest point along a join: its nearer end)
      if(best>=0 && !placeNode.Contains(best)) placeNode.Add(best); }
    foreach(var src in placeNode){
      var dist = new double[nodes.Count]; var via = new int[nodes.Count]; for(int k=0;k<nodes.Count;k++){ dist[k]=double.MaxValue; via[k]=-1; }
      var pq = new SortedSet<Tuple<double,int>>(); dist[src]=0; pq.Add(Tuple.Create(0.0,src));
      while(pq.Count>0){ var t=pq.Min; pq.Remove(t); int u=t.Item2; if(t.Item1>dist[u] || t.Item1>pair*1.6) continue;
        foreach(int k in adjL[u]){ var e=edges[k]; int v = e.a==u ? e.b : e.a; double nd = dist[u]+cost(e); if(nd<dist[v]){ if(dist[v]<double.MaxValue) pq.Remove(Tuple.Create(dist[v],v)); dist[v]=nd; via[v]=k; pq.Add(Tuple.Create(nd,v)); } } }
      foreach(var dst in placeNode){ if(Math.Sqrt(Math.Pow(Wx(nodes[dst]/W)-Wx(nodes[src]/W),2)+Math.Pow(Wy(nodes[dst]%W)-Wy(nodes[src]%W),2))>pair) continue; int v=dst; int guard=0; while(v!=src && via[v]>=0 && guard++<100000){ var e=edges[via[v]]; e.keep=true; v = e.a==v ? e.b : e.a; } } }
    foreach(var e in edges) if(!e.gone && e.w>=busy) e.keep=true;
    int keptE = edges.Count(e=>e.keep && !e.gone), keptCells = edges.Where(e=>e.keep&&!e.gone).Sum(e=>e.path.Count);
    double keptLen = edges.Where(e=>e.keep&&!e.gone).Sum(e=>e.len), allLen = edges.Where(e=>!e.gone).Sum(e=>e.len);
    // ---- the picture ----
    var bmp = new Bitmap(px*4+30, px); var g = Graphics.FromImage(bmp); g.Clear(Color.Black); g.SmoothingMode=System.Drawing.Drawing2D.SmoothingMode.AntiAlias;
    double k2 = px / (double)W;
    Func<double,double,PointF> P = (wx,wy) => new PointF((float)((y0-wy)/cell*k2), (float)((x0-wx)/cell*k2));
    g.SetClip(new Rectangle(0,0,px,px));
    foreach(var sg in segs){ var a=P(sg.ax,sg.ay); var b=P(sg.bx,sg.by); if(a.X<-50&&b.X<-50) continue; int lv=(int)Math.Min(255,90+30*sg.w); g.DrawLine(new Pen(Color.FromArgb(lv,lv,60),1f), a, b); }
    g.ResetClip();
    var shadow = new SolidBrush(Color.FromArgb(40,90,90,140));
    for(int panel=1;panel<=2;panel++){ float ox = panel*(px+10);
      for(int q=0;q<W*H;q+=1){ if(band[q]==0) continue; int i=q/W, j=q%W; if(((i+j)&1)==0) g.FillRectangle(shadow, ox+(float)(j*k2), (float)(i*k2), (float)Math.Max(1,k2), (float)Math.Max(1,k2)); }
      foreach(var e in edges){ if(e.gone) continue; if(panel==2 && !e.keep) continue;
        int lv=(int)Math.Min(255,110+30*e.w); var pen = new Pen(panel==2 ? Color.FromArgb(255,lv,lv,90) : Color.FromArgb(255,90,200,255), panel==2?2.2f:1.4f);
        var raw = e.path.Select(q=> new PointF(ox+(float)((q%W+0.5)*k2), (float)((q/W+0.5)*k2))).ToList();
        var pts = Smooth(Simplify(raw, (float)(2.5/cell*k2)), 2).ToArray(); if(pts.Length>1) g.DrawLines(pen, pts); } }   // (as the game: PC.SIMPLE, PC.SMOOTH)
    // The fourth: what the game itself made (PathClean.lua), kept bright and the rest faint, as the world map draws it.
    { float ox = 3*(px+10); g.SetClip(new RectangleF(ox, 0, px, px));
      if(gameClean.Count==0) g.DrawString("the game hasn't made any yet (or not saved: reload after it ran)", new Font("Arial",11), Brushes.Gray, ox+10, 40);
      foreach(var ge in gameClean){ var pts = new List<PointF>(); for(int i=0;i+1<ge.Item1.Length;i+=2){ var a=P(ge.Item1[i], ge.Item1[i+1]); pts.Add(new PointF(ox+a.X, a.Y)); }
        if(pts.Count>1) g.DrawLines(ge.Item2 ? new Pen(Color.FromArgb(255,240,230,150),2.6f) : new Pen(Color.FromArgb(70,240,230,150),1.2f), pts.ToArray()); }
      g.ResetClip(); }
    for(int panel=0;panel<=3;panel++){ float ox=panel*(px+10); foreach(var pl in places){ var a=P(pl[0],pl[1]); if(a.X>=0 && a.X<=px) g.FillEllipse(Brushes.Red, ox+a.X-2.5f, a.Y-2.5f, 5, 5); } }
    g.DrawString("as kept now", new Font("Arial",12), Brushes.White, 4, 4);
    g.DrawString("middle lines, dead ends < " + spur + " yd gone", new Font("Arial",12), Brushes.White, px+14, 4);
    g.DrawString("kept here: ways between places, busy joins", new Font("Arial",12), Brushes.White, 2*px+24, 4);
    g.DrawString("what the game made (" + gameClean.Count + " joins)", new Font("Arial",12), Brushes.White, 3*px+34, 4);
    bmp.Save(outPath, System.Drawing.Imaging.ImageFormat.Png);
    return string.Format("area {0:N0} x {0:N0} yd around {1:N0}, {2:N0}; grid {3}x{3} of {4} yd\n", size, cx, cy, W, cell)
      + string.Format("1. thickened {0} yd each side: {1:N0} cells ({2:N0} sq yd)\n", radius, bandCells, bandCells*cell*cell)
      + string.Format("2. holes filled: {0:N0} cells\n", filled)
      + string.Format("3. thinned to middle lines: {0:N0} cells\n", skelCells)
      + string.Format("4. graph: {0} forks and ends, {1} joins\n", nodes.Count, edges0)
      + string.Format("5. dead ends under {0} yd pruned: {1}; {2} joins left, {3:N0} yd\n", spur, pruned, edges.Count(e=>!e.gone), allLen)
      + string.Format("6. places in the area {0}, on a road {1}; kept {2} joins, {3:N0} yd ({4:P0} of the length)", inside, placeNode.Count, keptE, keptLen, allLen>0?keptLen/allLen:0);
  }
  // The game's PC.Simplify (Ramer-Douglas-Peucker) and PC.Smooth (Chaikin, ends kept), on picture points.
  static List<PointF> Simplify(List<PointF> p, float tol){
    if(p.Count<=2) return p; var keep=new bool[p.Count]; keep[0]=keep[p.Count-1]=true; var st=new Stack<int[]>(); st.Push(new[]{0,p.Count-1});
    while(st.Count>0){ var s2=st.Pop(); int a=s2[0], b=s2[1]; double len=Math.Sqrt(Math.Pow(p[b].X-p[a].X,2)+Math.Pow(p[b].Y-p[a].Y,2)); double far=0; int at=-1;
      for(int i=a+1;i<b;i++){ double d = len==0 ? Math.Sqrt(Math.Pow(p[i].X-p[a].X,2)+Math.Pow(p[i].Y-p[a].Y,2)) : Math.Abs((p[b].X-p[a].X)*(p[a].Y-p[i].Y)-(p[a].X-p[i].X)*(p[b].Y-p[a].Y))/len; if(d>far){far=d; at=i;} }
      if(at>=0 && far>tol){ keep[at]=true; st.Push(new[]{a,at}); st.Push(new[]{at,b}); } }
    var o=new List<PointF>(); for(int i=0;i<p.Count;i++) if(keep[i]) o.Add(p[i]); return o; }
  static List<PointF> Smooth(List<PointF> p, int rounds){
    for(int r=0;r<rounds;r++){ int n=p.Count; if(n<3) return p; var o=new List<PointF>{ p[0] };
      for(int i=0;i<n-1;i++){ var a=p[i]; var b=p[i+1];
        if(i>0) o.Add(new PointF(0.75f*a.X+0.25f*b.X, 0.75f*a.Y+0.25f*b.Y));
        if(i<n-2) o.Add(new PointF(0.25f*a.X+0.75f*b.X, 0.25f*a.Y+0.75f*b.Y)); }
      o.Add(p[n-1]); p=o; }
    return p; }
  public static double[] Busiest(){ // the middle of the most walked ground: a default view
    double sx=0, sy=0, sw=0; foreach(var sg in segs){ double w=sg.w*sg.w; sx+=sg.ax*w; sy+=sg.ay*w; sw+=w; } return sw>0 ? new[]{ sx/sw, sy/sw } : new[]{ 0.0, 0.0 }; }
}
"@

$text = [IO.File]::ReadAllText($File)
if ($Source -ne "walks") { [PathLab]::LoadNetwork($text, $Cont) }
if ($Source -ne "network") { [PathLab]::LoadWalks($text, $Cont) }
[PathLab]::LoadClean($text, $Cont)
[PathLab]::LoadPlaces($text, [IO.File]::ReadAllText($diag), $Cont)
[PathLab]::log | ForEach-Object { $_ }
if ($Center) { $c = $Center.Split(",") | ForEach-Object { [double]$_ } } else { $c = [PathLab]::Busiest() }
[PathLab]::Run($c[0], $c[1], $Size, $Cell, $Radius, $Hole, $Spur, $Busy, $Reach, $Pair, $Out, $Px)
"PICTURE $Out"
