import SwiftUI
import AppKit
import Darwin
import SwiftTerm

// SSH runs under a local PTY so keyboard input, terminal modes and resizing
// propagate to the remote login-node PTY.
@MainActor final class ARCConsole:NSObject,ObservableObject,@preconcurrency LocalProcessTerminalViewDelegate {
 @Published var running=false
 @Published var session="No session"
 let view=LocalProcessTerminalView(frame:NSRect(x:0,y:0,width:1000,height:500),font:NSFont.monospacedSystemFont(ofSize:14,weight:.regular),options:TerminalOptions(scrollback:5000))
 let local:Bool
 init(local:Bool=false){self.local=local;super.init();view.processDelegate=self;view.feed(text:local ? "Local Mac terminal · choose Start local terminal.\r\n":"Connect to ARC, then choose Start login terminal.\r\n")}
 func startLocal(directory:String)throws{
  guard !running else{return}
  var env=ProcessInfo.processInfo.environment;env["TERM"]="xterm-256color"
  let shell=env["SHELL"] ?? "/bin/zsh"
  view.startProcess(executable:shell,args:["-l"],environment:env.map{"\($0.key)=\($0.value)"},currentDirectory:try LocalDirectories.url(directory).path)
  guard view.process.running else{throw Failure(message:"Unable to start local terminal.")}
  running=true;session="This Mac · local shell";view.window?.makeFirstResponder(view)
 }

 static func request(_ p:Profile)throws->String {
  try p.validate()
  let home=p.home.trimmingCharacters(in:.whitespacesAndNewlines)
  if home.isEmpty || home=="~" || home=="~/"{return "exec env TERM=xterm-256color bash -il"}
  guard home.hasPrefix("/") || home.hasPrefix("~/") else{throw Failure(message:"Use an absolute ARC directory or ~/.")}
  let destination=home.hasPrefix("~/") ? "\"$HOME\"/"+shellQuote(String(home.dropFirst(2))):shellQuote(home)
  return "cd -- "+destination+" && exec env TERM=xterm-256color bash -il"

 }
 func start(profile:Profile,ssh:[String],target:String)throws {
  guard !running else{return}
  let command=try Self.request(profile)
  var env=ProcessInfo.processInfo.environment;env["TERM"]="xterm-256color"
  view.feed(text:"\r\nConnecting to login node \(target)\r\nLogin node is not for compute intensive jobs.\r\n")
  view.startProcess(executable:"/usr/bin/ssh",args:ssh+["-o","BatchMode=yes","-tt",target,"bash -lc "+shellQuote(command)],environment:env.map{"\($0.key)=\($0.value)"})
  guard view.process.running else{throw Failure(message:"Unable to start SSH terminal.")}
  running=true;session="\(target) · login-node shell";view.window?.makeFirstResponder(view)
 }
 func write(_ text:String){guard running else{return};view.send(txt:text)}
 func stop(){signalProcess(SIGTERM)}
 func forceStop(){signalProcess(SIGKILL)}
 private func signalProcess(_ signal:Int32){
  guard running,view.process.running,view.process.shellPid>0 else{return}
  // Keep SwiftTerm's exit monitor active so it reaps the child and enables restart.
  if Darwin.kill(view.process.shellPid,signal)==0{
   session=signal==SIGKILL ? "Force closing terminal…":local ? "Closing local shell…":"Closing SSH session…"
  }else{session="Unable to close terminal: "+String(cString:strerror(errno))}
 }
 func sizeChanged(source:LocalProcessTerminalView,newCols:Int,newRows:Int){}
 func setTerminalTitle(source:LocalProcessTerminalView,title:String){}
 func hostCurrentDirectoryUpdate(source:TerminalView,directory:String?){}
 func processTerminated(source:TerminalView,exitCode:Int32?){running=false;session="Session ended (exit \(exitCode.map(String.init) ?? "unknown"))";view.feed(text:"\r\n[\(session)]\r\n")}
}

struct NativeTerminal:NSViewRepresentable {
 @ObservedObject var console:ARCConsole
 let dark:Bool
 func makeNSView(context:Context)->LocalProcessTerminalView{configure();return console.view}
 func updateNSView(_ view:LocalProcessTerminalView,context:Context){configure()}
 private func configure(){
  console.view.nativeForegroundColor=dark ? .white:.black
  console.view.nativeBackgroundColor=dark ? NSColor(calibratedWhite:0.04,alpha:1):.white
 }
}

extension Workspace {
 func confirmEndLocalTerminal()->Bool{guard localTerminal.running else{return true};let a=NSAlert();a.messageText="Close the local terminal?";a.informativeText="Quitting closes the Mac shell and may interrupt its foreground process.";a.addButton(withTitle:"Keep open");a.addButton(withTitle:"Close and quit");return a.runModal() == .alertSecondButtonReturn}
}
struct LocalConsoleView:View {
 @EnvironmentObject var s:Workspace
 @ObservedObject var console:ARCConsole
 @State var confirmStop=false
 var body:some View{VStack(alignment:.leading,spacing:12){
  Panel(title:"Local terminal"){
   Text("This shell runs on your Mac, not on an ARC login or compute node.").font(.callout)
   LabeledField(label:"Starting directory",value:$s.localHome).disabled(console.running)
   HStack{Button("Start local terminal"){do{try console.startLocal(directory:s.localHome)}catch{s.error=error.localizedDescription}}.disabled(console.running);Button("Interrupt (Ctrl-C)"){console.write("\u{0003}")}.disabled(!console.running);Button("Exit shell"){console.write("exit\n")}.disabled(!console.running);Button("Close session…"){confirmStop=true}.disabled(!console.running);Spacer();Text(console.session).font(.caption)}
  }
  NativeTerminal(console:console,dark:s.appearance=="Dark").frame(maxWidth:.infinity,maxHeight:.infinity).frame(minHeight:400).overlay(Rectangle().stroke(.gray.opacity(0.2)))
  Text("Defaults to ~/. Your starting directory is remembered and can be changed before opening a shell. Local commands use your Mac’s tools and permissions. ARC workloads still require SSH and Slurm.").font(.caption).foregroundStyle(.secondary)
 }.confirmationDialog("Close the local Mac shell?",isPresented:$confirmStop,titleVisibility:.visible){Button("Close session",role:.destructive){console.stop()}}}
}
