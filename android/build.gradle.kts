allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

// Saída do módulo raiz em build/ do projeto (F:). NÃO redirecionar build dos plugins
// para esse diretório: o código dos plugins fica em Pub\Cache (C:), e o Kotlin quebra
// com "this and base files have different roots" (F: vs C:).
val newBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
