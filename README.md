# 🏋️‍♂️ GymBro

**Tu compañero de entrenamiento 100% offline para registrar rutinas, controlar tus marcas y medir tu progreso diario.**

![Flutter](https://img.shields.io/badge/Flutter-02569B?style=for-the-badge&logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-0175C2?style=for-the-badge&logo=dart&logoColor=white)
![MySQL](https://img.shields.io/badge/MySQL-4479A1?style=for-the-badge&logo=mysql&logoColor=white)
![Android](https://img.shields.io/badge/Android-3DDC84?style=for-the-badge&logo=android&logoColor=white)

---

## 📱 Vista previa

> 💡 *Consejo: Añade aquí 2 o 3 capturas de pantalla (o un GIF corto) desde tu móvil mostrando la pantalla de rutinas y el registro de series.*

<!-- Descomenta y reemplaza las rutas cuando subas tus imágenes a una carpeta /screenshots
<p align="center">
  <img src="screenshots/home.png" width="250" alt="Pantalla principal" />
  <img src="screenshots/rutina.png" width="250" alt="Registro de entrenamiento" />
  <img src="screenshots/progreso.png" width="250" alt="Métricas y volumen" />
</p>
-->

---

## ✨ Características principales

* **Gestión de rutinas personalizadas:** Crea, edita y organiza tus propias rutinas de entrenamiento adaptadas a tus objetivos.
* **Registro detallado de sesiones:** Controla series, repeticiones y cargas (pesos) en cada ejercicio para llevar un seguimiento real de tu sobrecarga progresiva.
* **Catálogo ampliable:** Incluye ejercicios base y permite **añadir ejercicios propios** en cualquier momento.
* **Métricas de rendimiento:** Cálculo automático del **peso total levantado (volumen)** por sesión y estimación aproximada de las **calorías gastadas** en cada entrenamiento.

---

## 🛠️ Decisiones técnicas y arquitectura

* **Funcionamiento 100% Offline:** Diseñada para el uso real en el día a día dentro del gimnasio, donde la cobertura suele fallar. Los datos se persisten de forma local para garantizar acceso inmediato sin depender de conexión a internet.
* **Diseño Responsive y Adaptativo:** Interfaz optimizada tanto para orientación **vertical como horizontal**, adaptándose de forma fluida a distintos tamaños y formatos de pantalla.
* **Base multiplataforma:** Desarrollada en **Flutter**, enfocada principalmente en **Android** (distribución mediante APK) con soporte base para **Web** e **iOS**.

---

## 💻 Stack tecnológico

* **Lenguaje:** Dart
* **Framework:** Flutter
* **Base de datos:** MySQL / Almacenamiento local
* **Plataforma principal:** Android (APK)

---

## 🚀 Instalación y uso

### Opción 1: Instalar en Android (APK)
1. Descarga el archivo `.apk` desde la sección de [Releases](https://github.com/dortmor/GymBro/releases) del repositorio *(si aún no has creado una Release, puedes generar el APK con el comando de abajo)*.
2. Habilita la instalación de aplicaciones de orígenes desconocidos en tu dispositivo Android e instala el archivo.

### Opción 2: Ejecutar en local (Desarrollo)
Asegúrate de tener instalado [Flutter SDK](https://docs.flutter.dev/get-started/install) y un emulador o dispositivo físico conectado.

```bash
# 1. Clona el repositorio
git clone [https://github.com/dortmor/GymBro.git](https://github.com/dortmor/GymBro.git)

# 2. Entra en el directorio del proyecto
cd GymBro

# 3. Instala las dependencias
flutter pub get

# 4. Ejecuta la aplicación
flutter run
