/*
 * URLActionTests.swift
 * CPUtilKitTests
 */

import Foundation
import Testing

@testable import CPUtilKit



@Suite("URL actions")
struct URLActionTests {

	/* The URLs of the README: changing them breaks users’ shortcuts. */
	@Test("Parses the documented actions", arguments: [
		("cputil://execute-action?name=toggle-window",              URLAction.toggleWindow),
		("cputil://execute-action?name=show-window",                URLAction.showWindow),
		("cputil://execute-action?name=hide-window",                URLAction.hideWindow),
		("cputil://execute-action?name=toggle-full-screen-hiding",  URLAction.toggleFullScreenHiding),
		("cputil://execute-action?name=enable-full-screen-hiding",  URLAction.enableFullScreenHiding),
		("cputil://execute-action?name=disable-full-screen-hiding", URLAction.disableFullScreenHiding),
		("cputil://execute-action?name=toggle-fill-screen-hiding",  URLAction.toggleFillScreenHiding),
		("cputil://execute-action?name=enable-fill-screen-hiding",  URLAction.enableFillScreenHiding),
		("cputil://execute-action?name=disable-fill-screen-hiding", URLAction.disableFillScreenHiding),
		("cputil://execute-action?name=set-opacity&value=0.6",      URLAction.setOpacity(.absolute(0.6))),
		("cputil://execute-action?name=set-opacity&value=+0.1",     URLAction.setOpacity(.relative(0.1))),
		("cputil://execute-action?name=set-opacity&value=-0.1",     URLAction.setOpacity(.relative(-0.1))),
		("cputil://execute-action?name=open-settings",              URLAction.openSettings(pane: nil)),
		("cputil://execute-action?name=open-settings&pane=general", URLAction.openSettings(pane: .general)),
		("cputil://execute-action?name=open-settings&pane=load",    URLAction.openSettings(pane: .load)),
		("cputil://execute-action?name=open-settings&pane=window",  URLAction.openSettings(pane: .window)),
		("cputil://execute-action?name=open-settings&pane=menu-bar", URLAction.openSettings(pane: .menuBar)),
		("cputil://execute-action?name=open-settings&pane=dock",    URLAction.openSettings(pane: .dock)),
		("cputil://execute-action?name=open-settings&pane=skins",   URLAction.openSettings(pane: .skins)),
		("cputil://execute-action?name=move-window&corner=top-left",      URLAction.moveWindow(.corner(.topLeft))),
		("cputil://execute-action?name=move-window&corner=top-right",     URLAction.moveWindow(.corner(.topRight))),
		("cputil://execute-action?name=move-window&corner=bottom-left",   URLAction.moveWindow(.corner(.bottomLeft))),
		("cputil://execute-action?name=move-window&corner=bottom-right",  URLAction.moveWindow(.corner(.bottomRight))),
		("cputil://execute-action?name=move-window&x=100&y=40",           URLAction.moveWindow(.position(x: .absolute(100), y: .absolute(40)))),
		("cputil://execute-action?name=move-window&x=+10&y=-5",           URLAction.moveWindow(.position(x: .relative(10), y: .relative(-5)))),
		("cputil://execute-action?name=move-window&y=-1",                 URLAction.moveWindow(.position(x: nil, y: .relative(-1)))),
		("cputil://execute-action?name=select-skin&skin=Default",         URLAction.selectSkin(name: "Default", move: nil)),
		("cputil://execute-action?name=select-skin&skin=My%20Skin&corner=bottom-right", URLAction.selectSkin(name: "My Skin", move: .corner(.bottomRight))),
		("cputil://execute-action?name=select-skin&skin=Default&x=0&y=+20", URLAction.selectSkin(name: "Default", move: .position(x: .absolute(0), y: .relative(20)))),
		("cputil://execute-action?name=launch",                     URLAction.launch),
		("cputil://execute-action?name=quit",                       URLAction.quit),
	])
	func parsesDocumentedActions(url: String, action: URLAction) throws {
		#expect(URLAction(url: try #require(URL(string: url))) == action)
	}

	@Test("Ignores case and other query items")
	func isLenient() throws {
		#expect(URLAction(url: try #require(URL(string: "CPUTIL://Execute-Action?name=Toggle-Window"))) == .toggleWindow)
		#expect(URLAction(url: try #require(URL(string: "cputil://execute-action?source=raycast&name=hide-window"))) == .hideWindow)
		#expect(URLAction(url: try #require(URL(string: "cputil://execute-action?name=open-settings&pane=MenuBar"))) == .openSettings(pane: .menuBar))
		#expect(URLAction(url: try #require(URL(string: "cputil://execute-action?name=move-window&corner=Top-Left"))) == .moveWindow(.corner(.topLeft)))
		/* “+” encoded by a tool. */
		#expect(URLAction(url: try #require(URL(string: "cputil://execute-action?name=set-opacity&value=%2B.25"))) == .setOpacity(.relative(0.25)))
	}

	@Test("Rejects other URLs", arguments: [
		"cputil://execute-action?name=bogus",
		"cputil://execute-action",
		"cputil://execute-action?name=",
		"cputil://other-action?name=toggle-window",
		"rectangle://execute-action?name=toggle-window",
		"file:///tmp/Skin.cputil",
		"cputil://execute-action?name=open-settings&pane=bogus",
		"cputil://execute-action?name=open-settings&pane=",
		"cputil://execute-action?name=set-opacity",
		"cputil://execute-action?name=set-opacity&value=",
		"cputil://execute-action?name=set-opacity&value=half",
		"cputil://execute-action?name=set-opacity&value=nan",
		"cputil://execute-action?name=set-opacity&value=inf",
		"cputil://execute-action?name=set-opacity&value=+-0.1",
		"cputil://execute-action?name=set-opacity&value=+",
		"cputil://execute-action?name=move-window",
		"cputil://execute-action?name=move-window&corner=middle",
		"cputil://execute-action?name=move-window&corner=top-left&x=10",
		"cputil://execute-action?name=move-window&x=abc",
		"cputil://execute-action?name=move-window&x=10&y=",
		"cputil://execute-action?name=select-skin",
		"cputil://execute-action?name=select-skin&skin=",
		"cputil://execute-action?name=select-skin&skin=Default&corner=middle",
	])
	func rejectsOtherURLs(url: String) throws {
		#expect(URLAction(url: try #require(URL(string: url))) == nil)
	}

	@Test("Applies value changes")
	func appliesValueChanges() {
		#expect(ValueChange.absolute(0.6).applied(to: 0.2) == 0.6)
		#expect(ValueChange.relative(0.25).applied(to: 0.5) == 0.75)
		#expect(ValueChange.relative(-0.25).applied(to: 0.5) == 0.25)
		#expect(ValueChange.relative(0.1).applied(to: 0.35) == 0.45)
		#expect(ValueChange.relative(-0.1).applied(to: 0.3) == 0.2)
	}

}
