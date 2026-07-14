pluginManagement {
    repositories {
        google {
            content {
                includeGroupByRegex("com\\.android.*")
                includeGroupByRegex("com\\.google.*")
                includeGroupByRegex("androidx.*")
            }
        }
        mavenCentral()
        gradlePluginPortal()
    }
}
dependencyResolutionManagement {
    repositoriesMode.set(RepositoriesMode.FAIL_ON_PROJECT_REPOS)
    repositories {
        google()
        mavenCentral()
    }
}

rootProject.name = "SwiftPlus"
include(":app")
include(":core:designsystem")
include(":core:model")
include(":core:network")
include(":core:security")
include(":data")
include(":domain")
include(":feature:onboarding")
include(":feature:tv")
include(":core:datastore")