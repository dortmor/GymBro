<h1 align="center">GymBro</h1>

<p align="center">
  <strong>Aplicación móvil offline para el registro de entrenamientos, control de cargas y seguimiento del progreso.</strong>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Flutter-02569B?style=for-the-badge&logo=flutter&logoColor=white" alt="Flutter" />
  <img src="https://img.shields.io/badge/Dart-0175C2?style=for-the-badge&logo=dart&logoColor=white" alt="Dart" />
  <img src="https://img.shields.io/badge/MySQL-4479A1?style=for-the-badge&logo=mysql&logoColor=white" alt="MySQL" />
  <img src="https://img.shields.io/badge/Android-3DDC84?style=for-the-badge&logo=android&logoColor=white" alt="Android" />
</p>

<p align="center">
  <a href="#instalación-y-uso">Instalación</a> •
  <a href="#características">Características</a> •
  <a href="#arquitectura-y-decisiones-técnicas">Arquitectura</a> •
  <a href="#hoja-de-ruta">Hoja de ruta</a> •
  <a href="#licencia">Licencia</a>
</p>

---

## Descripción

GymBro es una aplicación móvil diseñada para su uso durante la sesión de entrenamiento. Permite crear rutinas personalizadas, registrar series, repeticiones y cargas, y consultar métricas de rendimiento como el volumen levantado o las calorías estimadas, sin depender de conexión a internet.

---

## Vista previa

<p align="center">
  <img src="Screenshots/1794244107212.jpg" width="250" alt="Pantalla principal" />
  <img src="Screenshots/1794244107514.jpg" width="250" alt="Registro de entrenamiento" />
  <img src="Screenshots/1794244108896.jpg" width="250" alt="Métricas y volumen" />
</p>

---

## Características

- **Gestión de rutinas:** creación, edición y organización de rutinas adaptadas a los objetivos del usuario.
- **Registro de sesiones:** seguimiento de series, repeticiones y cargas por ejercicio, con soporte para la sobrecarga progresiva.
- **Catálogo de ejercicios:** incluye un conjunto base de ejercicios y permite añadir ejercicios personalizados.
- **Métricas de rendimiento:**
  - Cálculo automático del volumen total (peso total levantado) por sesión.
  - Estimación aproximada de las calorías consumidas en cada entrenamiento.

---

## Arquitectura y decisiones técnicas

- **Funcionamiento offline:** los datos se persisten localmente, garantizando el acceso inmediato en entornos con cobertura limitada, como un gimnasio.
- **Diseño responsive:** interfaz optimizada para orientación vertical y horizontal, con adaptación a distintos tamaños de pantalla.
- **Base multiplataforma:** desarrollada con Flutter, orientada principalmente a Android (distribución mediante APK), con soporte base para Web e iOS.

---

## Stack tecnológico

| Área                 | Tecnología                    |
|----------------------|-------------------------------|
| Lenguaje             | Dart                          |
| Framework            | Flutter                       |
| Persistencia         | MySQL / almacenamiento local  |
| Plataforma principal | Android (APK)                 |

---

## Instalación y uso

### Opción 1: instalación en Android (APK)

1. Descargue el archivo `.apk` desde la sección [Releases](https://github.com/dortmor/GymBro/releases) del repositorio.
   > Si no hay una Release disponible, el APK puede generarse con `flutter build apk --release`.
2. En el dispositivo, habilite la instalación de aplicaciones de orígenes desconocidos e instale el archivo.

### Opción 2: ejecución en entorno local (desarrollo)

**Requisitos:** [Flutter SDK](https://docs.flutter.dev/get-started/install) instalado y un emulador o dispositivo físico conectado.

```bash
# 1. Clonar el repositorio
git clone https://github.com/dortmor/GymBro.git

# 2. Acceder al directorio del proyecto
cd GymBro

# 3. Instalar las dependencias
flutter pub get

# 4. Ejecutar la aplicación
flutter run
```

---

## Hoja de ruta

- [ ] Gráficas de evolución de cargas por ejercicio
- [ ] Exportación de datos (CSV / JSON)
- [ ] Recordatorios de entrenamiento
- [ ] Sincronización opcional en la nube

---

## Contribuciones

Las contribuciones son bienvenidas. Para cambios significativos, se recomienda abrir previamente un *issue* para discutir la propuesta.

1. Hacer un *fork* del proyecto.
2. Crear una rama para la funcionalidad (`git checkout -b feature/nueva-funcionalidad`).
3. Confirmar los cambios (`git commit -m "Añadir nueva funcionalidad"`).
4. Subir la rama (`git push origin feature/nueva-funcionalidad`).
5. Abrir un *Pull Request*.

---

## Licencia

Pendiente de definir. Se recomienda añadir un archivo `LICENSE` al repositorio (por ejemplo, MIT) y actualizar esta sección.
