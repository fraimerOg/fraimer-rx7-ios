import SwiftUI
import Security
import UIKit

@main struct RX7App: App {
    var body: some Scene { WindowGroup { RX7View().preferredColorScheme(.dark) } }
}

struct RX7VisualConfig: Codable {
    let revision: Int
    let accent_hex: String
    let background_url: String
    let logo_url: String
    let headline: String
    let subtitle: String
    let glow_strength: Double
    let telegram_url: String
    let whatsapp_url: String
    let release_notes: String
    var accent: Color {
        let rgb = UInt64(accent_hex.dropFirst(), radix: 16) ?? 0xC026FF
        return Color(red:Double((rgb >> 16) & 255)/255,green:Double((rgb >> 8) & 255)/255,blue:Double(rgb & 255)/255)
    }
}
struct RX7VisualSnapshot: Codable {
    let config: RX7VisualConfig
    let background: Data?
    let logo: Data?
    static var file: URL {
        FileManager.default.urls(for:.applicationSupportDirectory,in:.userDomainMask)[0].appendingPathComponent("RX7VisualSnapshot.json")
    }
    static func load() -> RX7VisualSnapshot? {
        guard let data=try? Data(contentsOf:file) else {return nil}
        return try? JSONDecoder().decode(Self.self,from:data)
    }
    func save() throws {
        try FileManager.default.createDirectory(at:Self.file.deletingLastPathComponent(),withIntermediateDirectories:true)
        try JSONEncoder().encode(self).write(to:Self.file,options:.atomic)
    }
}

struct RX7View: View {
    @Environment(\.scenePhase) private var phase
    @Environment(\.openURL) private var openURL
    @State private var key = ""
    @State private var status = ""
    @State private var expiry: Date?
    @State private var busy = false
    @State private var tab = 0
    @State private var edition = ""
    @State private var toggles = Array(repeating: false, count: 6)
    @AppStorage("rx7.color") private var colorIndex = 0
    @AppStorage("rx7.glow") private var glow = true
    @AppStorage("rx7.compact") private var compact = false
    @AppStorage("rx7.contrast") private var contrast = false
    @State private var supportMessage = false
    @State private var confirmKey = false
    private let names = ["AIM DRAG","AIM CUELLO","AIM CABEZA","AIM PECHO","BALAS MÁGICAS","ANTENA"]
    private let icons = ["scope","person.crop.circle","person.crop.circle.badge.checkmark","figure.stand","sparkles","antenna.radiowaves.left.and.right"]
    private let palette: [Color] = [Color(red:0.76,green:0.04,blue:1),.blue,.cyan,.green,.pink,.red,.orange,.white]
    private let colorNames = ["Morado","Azul","Cian","Verde","Rosa","Rojo","Ámbar","Blanco"]
    @State private var visual = RX7VisualSnapshot.load()
    @State private var syncingVisual = false
    @State private var showUpdate = false
    @State private var visualStatus = ""
    private var supportTelegram: String { visual?.config.telegram_url ?? "" }
    private var supportWhatsApp: String { visual?.config.whatsapp_url ?? "" }
    var neon: Color { colorIndex == 0 ? (visual?.config.accent ?? palette[0]) : palette[min(max(colorIndex,0),palette.count-1)] }
    var glowLevel: Double { glow ? (visual?.config.glow_strength ?? 0.65) : 0.12 }
    // Remote background is a violet master image; rotate its hue to the selected accent.
    var themeSaturation: Double { colorIndex == 7 ? 0 : 1 }
    var backgroundHue: Angle {
        var target: CGFloat=0
        var saturation: CGFloat=0
        var brightness: CGFloat=0
        var alpha: CGFloat=0
        guard UIColor(neon).getHue(&target,saturation:&saturation,brightness:&brightness,alpha:&alpha), saturation>0.01 else { return .zero }
        // The master violet is approximately 280 degrees.
        return .degrees(Double(target)*360-280)
    }
    var appVersion: String { Bundle.main.object(forInfoDictionaryKey:"CFBundleShortVersionString") as? String ?? "3.3" }
    var spacing: CGFloat { compact ? 6 : 12 }
    func gamer(_ size:CGFloat) -> Font { .system(size:size,weight:.black,design:.default).italic() }
    // Preserve the artwork's light and dark detail while applying a single global accent.
    func themedArtwork(_ image: UIImage) -> some View {
        ZStack {
            Image(uiImage:image).resizable().scaledToFit().saturation(0)
            Image(uiImage:image).resizable().scaledToFit().saturation(0)
                .colorMultiply(neon).opacity(0.78)
        }
        .shadow(color:neon.opacity(glowLevel*0.55),radius:glow ? 4 : 0)
    }
    @ViewBuilder func art(_ name:String, fallback:String="sparkles") -> some View {
        if name == "logo", let data=visual?.logo, let image=UIImage(data:data) {
            themedArtwork(image)
        } else if let url=Bundle.main.url(forResource:name,withExtension:"png"), let image=UIImage(contentsOfFile:url.path) {
            themedArtwork(image)
        } else {
            Image(systemName:fallback).resizable().scaledToFit().foregroundColor(neon)
        }
    }
    var body: some View {
        ZStack {
            backdrop
            VStack(spacing:spacing) {
                header
                if let end=expiry, end>Date() {
                    ScrollView(showsIndicators:false) {
                        VStack(spacing:spacing) {
                            if tab==0 { editions(end) }
                            else if tab==1 { functions }
                            else { settings(end) }
                        }.padding(.horizontal,3).padding(.vertical,5)
                    }
                    navigation
                } else {
                    ScrollView { activation.padding(4) }
                }
            }.padding(.horizontal,14).padding(.vertical,7)
        }
        .onChange(of:phase) { p in if p == .active { Task { await syncVisual(); if !key.isEmpty { await activate() } } } }
        .task {
            await syncVisual()
            if key.isEmpty, let saved=storedLicense() { key=saved; await activate() }
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds:60_000_000_000)
                if Task.isCancelled { break }
                await syncVisual()
                if expiry != nil { await activate() }
            }
        }
        .sheet(isPresented:$showUpdate) { updateNotice.presentationDetents([.large]).preferredColorScheme(.dark) }
        .alert("Soporte",isPresented:$supportMessage) { Button("Aceptar",role:.cancel){} } message: { Text("El enlace de soporte todavía no está configurado.") }
        .confirmationDialog("¿Usar otra clave?",isPresented:$confirmKey,titleVisibility:.visible) {
            Button("Cambiar clave",role:.destructive) { clearLicense() }
            Button("Cancelar",role:.cancel){}
        }
    }
    var backgroundImage: UIImage? {
        if let data=visual?.background, let img=UIImage(data:data) {return img}
        if let url=Bundle.main.url(forResource:"background",withExtension:"png") {return UIImage(contentsOfFile:url.path)}
        return nil
    }
    var backdrop: some View {
        GeometryReader { g in
            ZStack {
                Color.black
                if let img=backgroundImage {
                    Image(uiImage:img).resizable()
                        .frame(width:g.size.width,height:g.size.height)
                        .hueRotation(backgroundHue)
                        .saturation(themeSaturation)
                        .opacity(glow ? 1 : 0.35)
                }
                RadialGradient(colors:[.clear,neon.opacity(glowLevel*0.12)],center:.center,startRadius:30,endRadius:max(g.size.width,g.size.height)*0.62)
            }
            .frame(width:g.size.width,height:g.size.height)
            .clipped()
        }.ignoresSafeArea(.all).allowsHitTesting(false)
    }
    var header: some View {
        panel {
            HStack(spacing:10) {
                art("logo",fallback:"crown.fill").frame(width:64,height:64).clipShape(RoundedRectangle(cornerRadius:13))
                VStack(alignment:.leading,spacing:3) {
                    (Text("FRAIMER ").foregroundColor(.white)+Text("RX7").foregroundColor(neon)).font(gamer(23)).lineLimit(1).minimumScaleFactor(0.55)
                    Text("L I C E N C I A S").font(.system(size:10,weight:.semibold)).foregroundColor(.white.opacity(0.8))
                }
                Spacer(minLength:0)
                Image(systemName:expiry == nil ? "lock.shield":"checkmark.shield.fill").font(.title2).foregroundColor(neon)
            }
        }
    }
    func heading(_ label:String)->some View {
        HStack(spacing:9) {
            Image(systemName:"chevron.right.2").foregroundColor(neon)
            Text(label).font(gamer(26)).foregroundColor(.white).minimumScaleFactor(0.55).lineLimit(1)
            Spacer(minLength:0)
            Image(systemName:"chevron.left.2").foregroundColor(neon)
        }.shadow(color:neon.opacity(glow ? 0.75:0),radius:5)
    }
    func licenseBadge(_ end:Date)->some View {
        panel {
            HStack(spacing:10) {
                Image(systemName:"checkmark.shield.fill").font(.title2).foregroundColor(neon)
                VStack(alignment:.leading,spacing:3) {
                    Text("LICENCIA ACTIVA").font(.headline.bold()).foregroundColor(neon)
                    Text("Válida hasta: "+end.formatted(date:.abbreviated,time:.shortened)).font(.caption).foregroundColor(.white)
                }
                Spacer(minLength:0)
            }
        }
    }
    func editions(_ end:Date)->some View {
        VStack(spacing:spacing) {
            licenseBadge(end)
            Image(systemName:"crown.fill").font(.system(size:36,weight:.black)).foregroundColor(neon).shadow(color:neon,radius:9)
            VStack(spacing:1) {
                if let title=visual?.config.headline, title != "SELECCIONA TU CAMPO DE BATALLA" {
                    Text(title).font(gamer(26)).foregroundColor(neon)
                } else {
                    Text("SELECCIONA TU").font(gamer(30)).foregroundColor(.white)
                    Text("CAMPO DE BATALLA").font(gamer(30)).foregroundColor(neon)
                }
            }.minimumScaleFactor(0.55).lineLimit(1).shadow(color:neon.opacity(0.7),radius:5)
            Text(visual?.config.subtitle ?? "Elige la versión de Free Fire en la que deseas jugar.").font(.subheadline).foregroundColor(.white).multilineTextAlignment(.center)
            ForEach(0..<2,id:\.self) { i in
                Button {
                    edition=i==0 ? "FREE FIRE":"FREE FIRE MAX"
                    tab=1
                } label: {
                    panel {
                        HStack(spacing:12) {
                            art(i==0 ? "freefire":"freefiremax",fallback:"gamecontroller.fill").frame(width:96,height:76).clipShape(RoundedRectangle(cornerRadius:12))
                            VStack(alignment:.leading,spacing:4) {
                                Text(i==0 ? "FREE FIRE":"FREE FIRE MAX").font(gamer(21)).foregroundColor(i==0 ? .white:neon).lineLimit(1).minimumScaleFactor(0.55)
                                Text(i==0 ? "Edición Normal":"Edición MAX").font(.subheadline).foregroundColor(.white.opacity(0.8))
                            }
                            Spacer(minLength:0)
                            Image(systemName:"chevron.right").font(.headline).foregroundColor(neon)
                        }
                    }
                }.buttonStyle(.plain)
            }
        }
    }
    var functions: some View {
        VStack(spacing:spacing) {
            panel {
                VStack(spacing:4) {
                    art("emblem",fallback:"crown.fill").frame(height:100)
                    Text("FRAIMER RX7").font(gamer(25)).foregroundColor(.white)
                    Text(edition.isEmpty ? "EDICIÓN VISUAL":edition+" · EDICIÓN VISUAL").font(.caption.bold()).foregroundColor(neon)
                }.frame(maxWidth:.infinity)
            }
            heading("FUNCIONES")
            Text("VISTA PREVIA · OPCIONES DE JUEGO DESHABILITADAS").font(.system(size:9,weight:.semibold)).foregroundColor(.white).multilineTextAlignment(.center)
            ForEach(0..<names.count,id:\.self) { i in
                panel {
                    HStack(spacing:10) {
                        art("function-\(i)",fallback:icons[i]).frame(width:35,height:35)
                        Rectangle().fill(neon.opacity(0.6)).frame(width:1,height:28)
                        Text(names[i]).font(gamer(18)).foregroundColor(.white).minimumScaleFactor(0.6).lineLimit(1)
                        Spacer(minLength:0)
                        Toggle("",isOn:$toggles[i]).labelsHidden().tint(neon).accessibilityLabel(names[i])
                    }
                }
            }
        }
    }
    func settings(_ end:Date)->some View {
        VStack(spacing:spacing) {
            heading("Licencia Fraimer Rx7")
            Text(edition.isEmpty ? "FREE FIRE":edition).font(gamer(20)).foregroundColor(.white)
            panel {
                VStack(alignment:.leading,spacing:10) {
                    HStack {
                        Image(systemName:"checkmark.shield.fill").font(.largeTitle).foregroundColor(neon)
                        Text("Estado de la licencia").font(.headline).foregroundColor(.white)
                        Spacer(minLength:0)
                        Text("Activa").font(.caption.bold()).foregroundColor(neon).padding(6).overlay(Capsule().stroke(neon))
                    }
                    TimelineView(.periodic(from:.now,by:60)) { ctx in
                        let minutes=max(0,Int(end.timeIntervalSince(ctx.date))/60)
                        Label("Tiempo restante: \(minutes/1440) d · \((minutes%1440)/60) h · \(minutes%60) min",systemImage:"clock").font(.subheadline)
                    }
                    Label("Vence el: "+end.formatted(date:.abbreviated,time:.shortened),systemImage:"calendar").font(.subheadline)
                    Text(status.isEmpty ? "Verificada con el servidor.":status).font(.caption).foregroundColor(.green)
                    action(busy ? "Verificando...":"Verificar con el servidor","arrow.clockwise",filled:true) { Task { await activate() } }.disabled(busy)
                    action("Usar otra clave","key.fill") { confirmKey=true }.disabled(busy)
                }
            }
            action("Soporte por Telegram","paperplane.fill") { openSupport(supportTelegram) }
            action("Soporte por WhatsApp","message.fill") { openSupport(supportWhatsApp) }
            heading("APARIENCIA")
            action(syncingVisual ? "Sincronizando..." : "Buscar actualización visual","arrow.triangle.2.circlepath") { Task { await syncVisual(manual:true) } }.disabled(syncingVisual)
            if !visualStatus.isEmpty { Text(visualStatus).font(.caption).foregroundColor(.white) }
            panel {
                VStack(alignment:.leading,spacing:10) {
                    Label("Color del panel",systemImage:"paintpalette.fill").font(.headline)
                    LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:5),count:4),spacing:8) {
                        ForEach(0..<palette.count,id:\.self) { i in
                            Button { colorIndex=i } label: {
                                VStack(spacing:4) {
                                    ZStack {
                                        Circle().fill(palette[i]).frame(width:20,height:20)
                                        if colorIndex==i { Image(systemName:"checkmark").font(.caption.bold()).foregroundColor(.white) }
                                    }
                                    Text(colorNames[i]).font(.caption2.bold()).foregroundColor(.white)
                                }.frame(maxWidth:.infinity).padding(6).background(palette[i].opacity(colorIndex==i ? 0.23:0.06)).overlay(RoundedRectangle(cornerRadius:9).stroke(palette[i],lineWidth:colorIndex==i ? 2:1))
                            }.buttonStyle(.plain)
                        }
                    }
                }
            }
            appearance("Iluminación del tema","Ajusta el brillo de la interfaz","sun.max.fill",$glow)
            appearance("Vista compacta","Reduce el espacio entre controles","arrow.down.right.and.arrow.up.left",$compact)
            appearance("Alto contraste","Resalta el texto y los bordes","circle.lefthalf.filled",$contrast)
            action("Restablecer controles","arrow.counterclockwise") { toggles=Array(repeating:false,count:6) }
        }
    }
    func appearance(_ title:String,_ subtitle:String,_ symbol:String,_ value:Binding<Bool>)->some View {
        panel {
            Toggle(isOn:value) {
                HStack(spacing:9) {
                    Image(systemName:symbol).font(.title3).foregroundColor(neon)
                    VStack(alignment:.leading,spacing:2) {
                        Text(title).font(.subheadline.bold()).foregroundColor(.white)
                        Text(subtitle).font(.caption2).foregroundColor(.white.opacity(contrast ? 1:0.7))
                    }
                }
            }.tint(neon)
        }
    }
    var activation: some View {
        VStack(spacing:20) {
            art("emblem",fallback:"crown.fill").frame(height:155)
            panel {
                VStack(spacing:15) {
                    Text("ACTIVACIÓN DE LICENCIA").font(gamer(22)).foregroundColor(.white).multilineTextAlignment(.center)
                    Text("Ingresa tu key para activar RX7").font(.subheadline)
                    SecureField("RX7-XXXX-XXXX-XXXX-XXXX",text:$key).textInputAutocapitalization(.never).autocorrectionDisabled().padding(12).background(.white.opacity(0.07)).clipShape(RoundedRectangle(cornerRadius:10))
                    action(busy ? "Comprobando...":"ACTIVAR LICENCIA","checkmark.shield.fill",filled:true) { Task { await activate() } }.disabled(busy || key.isEmpty)
                    if !status.isEmpty { Text(status).font(.caption).multilineTextAlignment(.center) }
                }
            }
        }.padding(.top,20)
    }
    var navigation: some View {
        HStack(spacing:5) {
            ForEach(0..<3,id:\.self) { i in
                Button { tab=i } label: {
                    VStack(spacing:4) {
                        Image(systemName:["square.grid.2x2","square.stack.3d.up","gearshape"][i]).font(.system(size:20,weight:.semibold))
                        Text(["Ediciones","Funciones","Ajustes"][i]).font(.system(size:11,weight:.bold))
                    }.frame(maxWidth:.infinity).padding(.vertical,9).foregroundColor(tab==i ? neon:.gray).background(neon.opacity(tab==i ? 0.2:0)).clipShape(RoundedRectangle(cornerRadius:12)).overlay(RoundedRectangle(cornerRadius:12).stroke(tab==i ? neon:.clear,lineWidth:1.5))
                }.buttonStyle(.plain)
            }
        }.padding(5).background(Color.black).clipShape(RoundedRectangle(cornerRadius:16)).overlay(RoundedRectangle(cornerRadius:16).stroke(neon,lineWidth:1.2))
    }
    func panel<C:View>(@ViewBuilder content:()->C)->some View {
        content().padding(compact ? 9:13).frame(maxWidth:.infinity,alignment:.leading).foregroundColor(.white)
            .background(LinearGradient(colors:[neon.opacity(0.13),Color.black.opacity(contrast ? 0.95 : 0.68),neon.opacity(0.1)],startPoint:.topLeading,endPoint:.bottomTrailing))
            .clipShape(RoundedRectangle(cornerRadius:17))
            .overlay(RoundedRectangle(cornerRadius:17).stroke(LinearGradient(colors:[.white.opacity(contrast ? 0.95:0.7),neon,neon.opacity(0.65)],startPoint:.topLeading,endPoint:.bottomTrailing),lineWidth:contrast ? 2.2:1.4))
            .shadow(color:neon.opacity(glowLevel),radius:glow ? 7:2)
    }
    func action(_ title:String,_ icon:String,filled:Bool=false,perform:@escaping ()->Void)->some View {
        Button(action:perform) {
            HStack(spacing:9) {
                Image(systemName:icon).foregroundColor(filled ? .white:neon)
                Text(title).font(.subheadline.bold()).foregroundColor(.white)
                Spacer(minLength:0)
                if !filled { Image(systemName:"chevron.right").foregroundColor(neon) }
            }.padding(12).frame(maxWidth:.infinity)
                .background(LinearGradient(colors:filled ? [neon.opacity(0.8),neon.opacity(0.35),neon.opacity(0.85)]:[Color.black.opacity(0.72),Color.black.opacity(0.65)],startPoint:.top,endPoint:.bottom))
                .clipShape(RoundedRectangle(cornerRadius:12)).overlay(RoundedRectangle(cornerRadius:12).stroke(neon,lineWidth:1.2))
        }.buttonStyle(.plain)
    }
    var updateNotice: some View {
        ZStack {
            backdrop
            ScrollView {
                VStack(spacing:18) {
                    art("logo",fallback:"crown.fill").frame(height:100)
                    Text("F R A I M E R · UPDATE SYSTEM").font(.caption.bold()).tracking(2)
                    panel {
                        VStack(spacing:15) {
                            Image(systemName:"shield.checkered").font(.system(size:46)).foregroundColor(neon)
                            Text("ACTUALIZACIÓN COMPLETADA").font(gamer(25)).multilineTextAlignment(.center)
                            Text("Tu experiencia RX7 ha sido mejorada correctamente.").font(.subheadline).multilineTextAlignment(.center)
                            Divider()
                            HStack { Text("Versión visual"); Spacer(); Text("\(appVersion) · R\(visual?.config.revision ?? 1)") }
                            HStack { Text("Sincronización"); Spacer(); Text("Exitosa").foregroundColor(.green) }
                            HStack { Text("Licencia"); Spacer(); Text((expiry ?? .distantPast)>Date() ? "Activa":"Pendiente de validar").foregroundColor((expiry ?? .distantPast)>Date() ? .green:.orange) }
                            Divider()
                            Text("NOVEDADES").font(gamer(18)).frame(maxWidth:.infinity,alignment:.leading)
                            Text(visual?.config.release_notes ?? "").font(.subheadline).frame(maxWidth:.infinity,alignment:.leading)
                            action("DISFRUTAR LA ACTUALIZACIÓN","checkmark",filled:true) { showUpdate=false }
                        }
                    }
                    Text("RX7 PREMIUM · SECURE UPDATE SYSTEM").font(.caption2).foregroundColor(.gray)
                }.padding(20)
            }
        }
    }
    func fetchArtwork(_ address:String) async throws -> Data? {
        if address.isEmpty {return nil}
        guard let url=URL(string:address),url.scheme=="https",url.host != nil else {throw URLError(.badURL)}
        let (data,response)=try await URLSession.shared.data(for:URLRequest(url:url,timeoutInterval:20))
        guard let http=response as? HTTPURLResponse, http.statusCode==200, http.url?.scheme=="https",
              data.count<=6_000_000, let image=UIImage(data:data),
              image.size.width<=4096,image.size.height<=4096 else {throw URLError(.cannotDecodeContentData)}
        return data
    }
    @MainActor func syncVisual(manual:Bool=false) async {
        guard !syncingVisual else {return}
        syncingVisual=true
        defer {syncingVisual=false}
        do {
            let url=URL(string:"https://fbamendlqyhirwkabcjk.supabase.co/rest/v1/rx7_visual_config?id=eq.1&select=*")!
            var req=URLRequest(url:url,cachePolicy:.reloadIgnoringLocalCacheData,timeoutInterval:15)
            req.setValue("sb_publishable_L7Y3vBaxonypaw9PXeN2nA_vz7rfdkq",forHTTPHeaderField:"apikey")
            let (data,response)=try await URLSession.shared.data(for:req)
            guard (response as? HTTPURLResponse)?.statusCode==200,
                  let config=try JSONDecoder().decode([RX7VisualConfig].self,from:data).first else {throw URLError(.badServerResponse)}
            let previous=visual?.config.revision ?? 0
            guard config.revision>previous else {if manual {visualStatus="Estás al día."};return}
            let background=try await fetchArtwork(config.background_url)
            let logo=try await fetchArtwork(config.logo_url)
            let next=RX7VisualSnapshot(config:config,background:background,logo:logo)
            try next.save()
            visual=next
            visualStatus="Configuración visual sincronizada · R\(config.revision)"
            if previous>0 || config.revision>1 {showUpdate=true}
        } catch {
            if manual {visualStatus="No se pudo sincronizar. Se conserva el diseño anterior."}
        }
    }
    func clearLicense() {
        let q:[String:Any]=[kSecClass as String:kSecClassGenericPassword,kSecAttrService as String:"app.fraimerrx7.licenses",kSecAttrAccount as String:"license-key"]
        SecItemDelete(q as CFDictionary)
        key=""; expiry=nil; status=""; tab=0; toggles=Array(repeating:false,count:6)
    }
    func openSupport(_ address:String) {
        guard !address.isEmpty,let url=URL(string:address),url.scheme=="https" else {supportMessage=true;return}
        openURL(url)
    }
 @MainActor func activate() async {
 guard !busy else { return }
 busy = true
 defer { busy = false }
 do {
 var req = URLRequest(url:URL(string:"https://fbamendlqyhirwkabcjk.supabase.co/functions/v1/fraimer-licenses/v1/activate")!,timeoutInterval:20)
 req.httpMethod = "POST"
 req.setValue("application/json",forHTTPHeaderField:"Content-Type")
 req.httpBody = try JSONEncoder().encode(["key":key.trimmingCharacters(in:.whitespacesAndNewlines),"device_token":try deviceToken()])
 let (data,response) = try await URLSession.shared.data(for:req)
 let result = try JSONDecoder().decode(LicenseResult.self,from:data)
 if (response as? HTTPURLResponse)?.statusCode == 200, result.active == true, let end = result.expires_at, end > Date().timeIntervalSince1970 {
 expiry = Date(timeIntervalSince1970:end); status = "Licencia activa"; saveLicense(key.trimmingCharacters(in:.whitespacesAndNewlines))
 } else { expiry = nil; status = result.error == "device_mismatch" ? "Licencia vinculada a otro dispositivo" : "Licencia inválida, vencida o revocada" }
 } catch { expiry = nil; status = "No se pudo verificar la licencia" }
 }
 func storedLicense() -> String? {
 let q:[String:Any] = [kSecClass as String:kSecClassGenericPassword,kSecAttrService as String:"app.fraimerrx7.licenses",kSecAttrAccount as String:"license-key",kSecReturnData as String:true,kSecMatchLimit as String:kSecMatchLimitOne]
 var result:CFTypeRef?
 guard SecItemCopyMatching(q as CFDictionary,&result) == errSecSuccess, let data=result as? Data else { return nil }
 return String(data:data,encoding:.utf8)
 }
 func saveLicense(_ value:String) {
 let q:[String:Any] = [kSecClass as String:kSecClassGenericPassword,kSecAttrService as String:"app.fraimerrx7.licenses",kSecAttrAccount as String:"license-key"]
 let data=Data(value.utf8)
 let code=SecItemUpdate(q as CFDictionary,[kSecValueData as String:data] as CFDictionary)
 if code == errSecItemNotFound {
 var item=q; item[kSecValueData as String]=data; item[kSecAttrAccessible as String]=kSecAttrAccessibleWhenUnlockedThisDeviceOnly
 if SecItemAdd(item as CFDictionary,nil) != errSecSuccess { status = "Licencia activa; no se pudo guardar la clave" }
 } else if code != errSecSuccess { status = "Licencia activa; no se pudo guardar la clave" }
 }
 struct LicenseResult: Decodable { let active:Bool?; let expires_at:Double?; let error:String? }
 func deviceToken() throws -> String {
 let q:[String:Any] = [kSecClass as String:kSecClassGenericPassword,kSecAttrService as String:"app.fraimerrx7.licenses",kSecAttrAccount as String:"installation"]
 var lookup=q; lookup[kSecReturnData as String]=true; lookup[kSecMatchLimit as String]=kSecMatchLimitOne
 var result:CFTypeRef?
 let code=SecItemCopyMatching(lookup as CFDictionary,&result)
 if code == errSecSuccess, let data=result as? Data, let token=String(data:data,encoding:.utf8) { return token }
 guard code == errSecItemNotFound else { throw URLError(.cannotLoadFromNetwork) }
 var bytes=[UInt8](repeating:0,count:32)
 guard bytes.withUnsafeMutableBytes({ SecRandomCopyBytes(kSecRandomDefault,$0.count,$0.baseAddress!) }) == errSecSuccess else { throw URLError(.cannotLoadFromNetwork) }
 let token=bytes.map { String(format:"%02x",$0) }.joined()
 var item=q; item[kSecValueData as String]=Data(token.utf8); item[kSecAttrAccessible as String]=kSecAttrAccessibleWhenUnlockedThisDeviceOnly
 let saved=SecItemAdd(item as CFDictionary,nil)
 if saved == errSecDuplicateItem { return try deviceToken() }
 guard saved == errSecSuccess else { throw URLError(.cannotLoadFromNetwork) }
 return token
 }

}
