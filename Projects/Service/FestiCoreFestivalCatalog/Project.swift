import ProjectDescription
import ProjectTemplatePlugin
import DependencyPlugin
import DependencyPackagePlugin

let project = Project.makeModule(
  name: "FestiCoreFestivalCatalog",
  product: .framework,
  dependencies: [
    .core(.network, .interface),
    .core(.utility),
    .domain(.festival, .interface),
    .domain(.festival),
    .service(.auth, .interface),
    .service(.device, .interface),
    .service(
      .metrics,
      .interface
    ),
    .SPM.alamofire,
  ],
  hasTests: true,
  hasInterface: false
)
