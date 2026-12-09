import SwiftUI
import WebKit

// App credentials use a private dotenv file; SSH keys remain managed by Connections.
enum EnvFile {
 static func read(_ url:URL)->[String:String]{
  guard let text=try? String(contentsOf:url,encoding:.utf8) else{return [:]}
  var values=[String:String]()
  for line in text.components(separatedBy:.newlines){let t=line.trimmingCharacters(in:.whitespaces);guard !t.hasPrefix("#"),let split=t.firstIndex(of:"=") else{continue};let key=String(t[..<split]).replacingOccurrences(of:"export ",with:"").trimmingCharacters(in:.whitespaces);var value=String(t[t.index(after:split)...]).trimmingCharacters(in:.whitespaces);if value.hasPrefix("\""),let d=value.data(using:.utf8),let decoded=try? JSONSerialization.jsonObject(with:d,options:.fragmentsAllowed) as? String{value=decoded}else if value.hasPrefix("'"),value.hasSuffix("'"){value=String(value.dropFirst().dropLast())};values[key]=value};return values
 }
 static func save(key:String,base:String,to url:URL)throws{
  var values=read(url);values["ARC_API_KEY"]=key;values["ARC_API_BASE"]=base
  let text=try values.keys.sorted().map{k in let d=try JSONSerialization.data(withJSONObject:values[k]!,options:.fragmentsAllowed);return k+"="+String(decoding:d,as:UTF8.self)}.joined(separator:"\n")+"\n"
  try text.write(to:url,atomically:true,encoding:.utf8);try FileManager.default.setAttributes([.posixPermissions:0o600],ofItemAtPath:url.path)
 }
}
@MainActor final class CodeWorkspace:NSObject,ObservableObject {
 @Published var folder=""
 @Published var fileDirectory=UserDefaults.standard.string(forKey:"codeFileDirectory") ?? "~/" {didSet{UserDefaults.standard.set(fileDirectory,forKey:"codeFileDirectory")}}
 @Published var filePath=""
 @Published var text=""
 @Published var original=""
 @Published var state="Project defaults to ~/. Choose Project folder… to change it."
 @Published var running=false
 @Published var agentRunning=false
 @Published var agentModel="DeepSeek-V4.1-Flash"
 @Published var showSettings=false
 let editor=WKWebView(frame:.zero,configuration:WKWebViewConfiguration())
 let agent=WKWebView(frame:.zero,configuration:WKWebViewConfiguration())
 let usage=WKWebView(frame:.zero,configuration:WKWebViewConfiguration())
 var editorProcess:Process?,agentProcess:Process?,agentOutput:Pipe?,editorOutput:Pipe?
 var agentPassword=UUID().uuidString,agentURL:URL?
 let support:URL
 var dirty:Bool{text != original}
 var projectDisplayPath:String{folder==NSHomeDirectory() ? "~/":folder}
 var resources:URL{Bundle.main.resourceURL!}
 var runtime:URL{resources.appendingPathComponent("CodeRuntime")}
 override init(){support=FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/ARC-Explorer");super.init();folder=UserDefaults.standard.string(forKey:"codeProject").flatMap{$0.isEmpty ? nil:$0} ?? NSHomeDirectory();agentModel=UserDefaults.standard.string(forKey:"codeModel") ?? "DeepSeek-V4.1-Flash";editor.configuration.userContentController.add(self,name:"arcCode");agent.navigationDelegate=self}
 func confirmDiscard()->Bool{if !dirty{return true};let a=NSAlert();a.messageText="Discard unsaved code changes?";a.addButton(withTitle:"Keep editing");a.addButton(withTitle:"Discard");return a.runModal() == .alertSecondButtonReturn}
 func chooseFolder(){guard confirmDiscard() else{return};let p=NSOpenPanel();p.directoryURL=URL(fileURLWithPath:folder);p.canChooseDirectories=true;p.canChooseFiles=false;if p.runModal() == .OK,let u=p.url{stop();folder=u.path;filePath="";text="";original="";UserDefaults.standard.set(folder,forKey:"codeProject");startEditor()}}
 func chooseFileDirectory(){let p=NSOpenPanel();p.canChooseFiles=false;p.canChooseDirectories=true;p.directoryURL=try? LocalDirectories.url(fileDirectory);if p.runModal() == .OK,let url=p.url{fileDirectory=url.path}}
 func openFile(){guard confirmDiscard() else{return};do{let p=NSOpenPanel();p.directoryURL=try LocalDirectories.url(fileDirectory);if p.runModal() == .OK,let u=p.url{let a=try u.resourceValues(forKeys:[.fileSizeKey]);guard (a.fileSize ?? 0)<=1024*1024 else{throw Failure(message:"Open files up to 1 MiB in the embedded editor.")};let content=try String(contentsOf:u,encoding:.utf8);text=content;filePath=u.path;original=text;fileDirectory=u.deletingLastPathComponent().path;pushDocument()}}catch{state=error.localizedDescription}}
 func newFile(){guard confirmDiscard() else{return};filePath="";text="";original="";pushDocument()}
 func saveFile(asNew:Bool=false){do{
  var destination=filePath
  if destination.isEmpty || asNew{let p=NSSavePanel();p.directoryURL=try LocalDirectories.url(fileDirectory);p.nameFieldStringValue=filePath.isEmpty ? "main.py":URL(fileURLWithPath:filePath).lastPathComponent;guard p.runModal() == .OK,let u=p.url else{return};destination=u.path}
  if destination==filePath,!filePath.isEmpty{let current=try String(contentsOfFile:filePath,encoding:.utf8);guard current==original else{throw Failure(message:"The file changed on disk (possibly by OpenCode). Reopen it before saving to avoid overwriting those edits.")}}
  try text.write(toFile:destination,atomically:true,encoding:.utf8);filePath=destination;original=text;fileDirectory=URL(fileURLWithPath:destination).deletingLastPathComponent().path;pushDocument();state="Saved · "+filePath
 }catch{state=error.localizedDescription}}
 func pushDocument(){let d:[String:Any]=["text":text,"path":filePath.isEmpty ? folder+"/untitled.py":filePath];editor.evaluateJavaScript("window.setDocument(\(pretty(d)))",completionHandler:nil)}
 func startEditor(){guard !folder.isEmpty,editorProcess?.isRunning != true else{return};do{
  let p=Process(),pipe=Pipe();p.executableURL=runtime.appendingPathComponent("node");p.arguments=[resources.appendingPathComponent("Code/editor-server.cjs").path,folder,String(ProcessInfo.processInfo.processIdentifier)];p.standardOutput=pipe;p.standardError=FileHandle.nullDevice;p.environment=["HOME":NSHomeDirectory(),"PATH":"/usr/bin:/bin"]
  pipe.fileHandleForReading.readabilityHandler={ [weak self] h in let data=h.availableData;guard !data.isEmpty else{return};let lines=String(decoding:data,as:UTF8.self).components(separatedBy:.newlines);for line in lines{if let d=line.data(using:.utf8),let o=try? JSONSerialization.jsonObject(with:d) as? [String:String],let address=o["url"],let u=URL(string:address){Task{@MainActor in self?.editor.load(URLRequest(url:u));self?.state="Monaco · Python support ready"}}}}
  p.terminationHandler={ [weak self] _ in Task{@MainActor in self?.running=false}};try p.run();editorProcess=p;editorOutput=pipe;running=true
 }catch{state=error.localizedDescription}}
 func stopAgent(){agentOutput?.fileHandleForReading.readabilityHandler=nil;if agentProcess?.isRunning==true{agentProcess?.terminate()};agentProcess=nil;agentOutput=nil;agentRunning=false;agentURL=nil;agent.loadHTMLString("",baseURL:nil)}
 func stop(){stopAgent();editorOutput?.fileHandleForReading.readabilityHandler=nil;if editorProcess?.isRunning==true{editorProcess?.terminate()};editorProcess=nil;editorOutput=nil;running=false}
 func startAgent(_ workspace:Workspace){guard !folder.isEmpty,!agentRunning else{return};do{
  guard !workspace.apiKey.isEmpty else{throw Failure(message:"Load or save your ARC API key from the .env controls first.")}
  guard let endpoint=URL(string:workspace.apiBase),endpoint.scheme=="https",endpoint.host != nil,endpoint.user==nil,endpoint.password==nil,endpoint.query==nil else{throw Failure(message:"Use an HTTPS ARC API base URL.")}
  try workspace.profile.validate()
  let dir=support.appendingPathComponent("code-agents");try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true,attributes:[.posixPermissions:0o700])
  let connection=dir.appendingPathComponent("connection.json")
  let profile=workspace.profile
  let c:[String:Any]=["host":profile.host,"user":profile.user,"port":profile.port,"identity":NSString(string:profile.identity).expandingTildeInPath,"socket":workspace.socket]
  try privateWrite(pretty(c),connection)
  let config:[String:Any]=["$schema":"https://opencode.ai/config.json","model":"ARC/"+agentModel,"enabled_providers":["ARC"],"autoupdate":false,"share":"disabled","compaction":["prune":false],"permission":["*":"ask","read":["*":"allow","*.env":"deny","*.env.*":"deny","**/.env":"deny","**/.env.*":"deny"],"glob":"allow","grep":"allow"],"instructions":[resources.appendingPathComponent("Code/ARC-INSTRUCTIONS.md").path],"provider":["ARC":["name":"ARC","npm":"@ai-sdk/openai-compatible","options":["baseURL":workspace.apiBase,"apiKey":"{env:ARC_API_KEY}","timeout":1800000,"headerTimeout":1800000],"models":[agentModel:["name":agentModel,"limit":["context":agentModel=="DeepSeek-V4.1-Flash" ? 1048576:131072,"output":16384]]]]],"mcp":["arc":["type":"local","command":[runtime.appendingPathComponent("node").path,resources.appendingPathComponent("Code/arc-mcp.cjs").path,connection.path],"enabled":true]]]
  let configURL=dir.appendingPathComponent("opencode.json");try privateWrite(pretty(config),configURL)
  let p=Process(),pipe=Pipe();p.executableURL=runtime.appendingPathComponent("opencode");p.arguments=["serve","--hostname","127.0.0.1","--port","0"];p.currentDirectoryURL=URL(fileURLWithPath:folder)
  // Isolate app configuration; never rewrite a user's global OpenCode setup.
  var env=ProcessInfo.processInfo.environment;env["OPENCODE_CONFIG"]=configURL.path;env["OPENCODE_CONFIG_DIR"]=dir.path;env["OPENCODE_DISABLE_PROJECT_CONFIG"]="true";env["OPENCODE_SERVER_PASSWORD"]=agentPassword;env["OPENCODE_SERVER_USERNAME"]="opencode";env["ARC_API_KEY"]=workspace.apiKey;env["OPENCODE_DISABLE_AUTOUPDATE"]="true";env["PATH"]=runtime.path+":/usr/bin:/bin:/usr/sbin:/sbin:/opt/homebrew/bin";p.environment=env
  p.standardOutput=pipe;p.standardError=pipe
  pipe.fileHandleForReading.readabilityHandler={ [weak self] h in let data=h.availableData;guard !data.isEmpty else{return};let line=String(decoding:data,as:UTF8.self);if let range=line.range(of:"http://127\\.0\\.0\\.1:[0-9]+",options:.regularExpression),let url=URL(string:String(line[range])){Task{@MainActor in guard let self else{return};self.agentURL=url;let directory=Data(self.folder.utf8).base64EncodedString().replacingOccurrences(of:"+",with:"-").replacingOccurrences(of:"/",with:"_").replacingOccurrences(of:"=",with:"");self.agent.load(URLRequest(url:url.appendingPathComponent(directory).appendingPathComponent("session")));self.state="OpenCode · ARC/\(self.agentModel) · remote actions require approval"}}}
  p.terminationHandler={ [weak self] p in Task{@MainActor in self?.agentRunning=false;if p.terminationStatus != 0{self?.state="OpenCode stopped. Check ARC credentials, connection, and project access."}}}
  try p.run();agentProcess=p;agentOutput=pipe;agentRunning=true;UserDefaults.standard.set(agentModel,forKey:"codeModel");state="Starting bundled OpenCode…"
 }catch{state=error.localizedDescription}}
 func privateWrite(_ text:String,_ url:URL)throws{try text.write(to:url,atomically:true,encoding:.utf8);try FileManager.default.setAttributes([.posixPermissions:0o600],ofItemAtPath:url.path)}
}
extension CodeWorkspace:WKScriptMessageHandler {
 func userContentController(_ userContentController:WKUserContentController,didReceive message:WKScriptMessage){guard message.webView===editor,message.frameInfo.isMainFrame,let data=message.body as? [String:Any],let kind=data["kind"] as? String else{return};switch kind{case "change":text=data["text"] as? String ?? text;case "save":saveFile();case "ready":pushDocument();default:break}}
}
extension CodeWorkspace:WKNavigationDelegate {
 func webView(_ webView:WKWebView,didReceive challenge:URLAuthenticationChallenge,completionHandler:@escaping(URLSession.AuthChallengeDisposition,URLCredential?)->Void){if challenge.protectionSpace.host=="127.0.0.1",challenge.protectionSpace.port==agentURL?.port,challenge.previousFailureCount==0{completionHandler(.useCredential,URLCredential(user:"opencode",password:agentPassword,persistence:.forSession))}else{completionHandler(.cancelAuthenticationChallenge,nil)}}
 func webView(_ webView:WKWebView,decidePolicyFor action:WKNavigationAction,decisionHandler:@escaping(WKNavigationActionPolicy)->Void){guard let u=action.request.url else{decisionHandler(.cancel);return};if u.scheme=="about" || (u.host=="127.0.0.1"&&u.port==agentURL?.port){decisionHandler(.allow)}else{decisionHandler(.cancel);if u.scheme=="https"{NSWorkspace.shared.open(u)}}}
}
struct CodeBrowser:NSViewRepresentable{let web:WKWebView;func makeNSView(context:Context)->WKWebView{web};func updateNSView(_ view:WKWebView,context:Context){}}
struct CodeAgentsView:View {
 @EnvironmentObject var s:Workspace
 @ObservedObject var code:CodeWorkspace
 var isAgent:Bool{s.tab=="OpenCode"}
 var body:some View{VStack(spacing:12){
  HStack{Button("Project folder…"){code.chooseFolder()};Text(code.projectDisplayPath).font(.system(size:11,design:.monospaced)).lineLimit(1).truncationMode(.middle);Spacer();Toggle("Workspace tools",isOn:$code.showSettings).toggleStyle(.button)}
  if code.showSettings{VStack(alignment:.leading,spacing:10){
   HStack{LabeledField(label:"Open / save folder",value:$code.fileDirectory);Button("Choose…"){code.chooseFileDirectory()}}
   Text("Monaco starts opening and saving in ~/. Your chosen folder is remembered; use Save As… to save a copy elsewhere.").font(.caption).foregroundStyle(.secondary)
   LabeledField(label:"ARC API URL",value:$s.apiBase)
   HStack{SecureField("ARC API key (.env)",text:$s.apiKey).textFieldStyle(.roundedBorder);Button("Load .env"){s.loadKey()};Button("Save .env"){s.saveKey()}}
   LabeledField(label:"OpenCode model",value:$code.agentModel)
   if isAgent{Text("Credentials: ~/Library/Application Support/ARC-Explorer/.env (private file). SSH reuses the saved Connections profile and private-key path. Connect there first for Duo. Restart OpenCode after changing credentials or connections.").font(.caption).foregroundStyle(.secondary)}
   HStack{Button("Review ARC agent rules"){NSWorkspace.shared.open(code.resources.appendingPathComponent("Code/ARC-INSTRUCTIONS.md"))};Button("Jobs + results"){s.tab="Jobs"}}
  }.padding(14).background(.primary.opacity(0.04),in:RoundedRectangle(cornerRadius:10))}
  if isAgent{HStack{Button(code.agentRunning ? "Stop OpenCode":"Start OpenCode"){if code.agentRunning{code.stopAgent()}else{code.startAgent(s)}}.disabled(code.folder.isEmpty);Button("Reload"){code.agent.reload()};Text("ARC/"+code.agentModel).font(.caption);Spacer();Text("SSH + Slurm · review actions before approving").font(.caption).foregroundStyle(.secondary)};CodeBrowser(web:code.agent).clipShape(RoundedRectangle(cornerRadius:10))}
  else{HStack{Button("New"){code.newFile()};Button("Open…"){code.openFile()};Button("Save"){code.saveFile()};Button("Save As…"){code.saveFile(asNew:true)};Text((code.filePath.isEmpty ? "untitled.py":URL(fileURLWithPath:code.filePath).lastPathComponent)+(code.dirty ? " •":"")).font(.caption);Spacer();Button("Use as Slurm script"){s.script=code.text;s.tab="Submit job"}.disabled(code.text.isEmpty)}.disabled(code.folder.isEmpty);CodeBrowser(web:code.editor).clipShape(RoundedRectangle(cornerRadius:10))}
  Text(code.state).font(.caption).foregroundStyle(.secondary).frame(maxWidth:.infinity,alignment:.leading)
 }.onAppear{code.startEditor();code.editor.evaluateJavaScript("window.setTheme(\(s.appearance=="Dark" ? "true":"false"))",completionHandler:nil)}.onChange(of:s.appearance){code.editor.evaluateJavaScript("window.setTheme(\(s.appearance=="Dark" ? "true":"false"))",completionHandler:nil)}}
}
struct UsageNotesView:View {
 @EnvironmentObject var s:Workspace
 var body:some View{VStack(spacing:12){HStack{Button{s.code.usage.goBack()}label:{Image(systemName:"chevron.left")};Button{s.code.usage.reload()}label:{Image(systemName:"arrow.clockwise")};Text("https://www.docs.arc.vt.edu/usage.html").font(.system(size:11,design:.monospaced));Spacer();Button("System browser"){NSWorkspace.shared.open(URL(string:"https://www.docs.arc.vt.edu/usage.html")!)}};CodeBrowser(web:s.code.usage).clipShape(RoundedRectangle(cornerRadius:10))}.onAppear{if s.code.usage.url==nil{s.code.usage.load(URLRequest(url:URL(string:"https://www.docs.arc.vt.edu/usage.html")!))}}}
}
