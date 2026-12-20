# SPDX-License-Identifier: MIT
cmake_minimum_required(VERSION 3.24)
project(WindowsOnAppleM4J715 C CXX)

option(J715_BUILD_DRIVERS "Build Windows ARM64 kernel drivers (.sys + .inf)" ON)
option(J715_BUILD_HOST_TESTS "Build portable host-side C unit & regression tests" OFF)

# Target-specific hardware safety defaults (NEVER disable on fanless J715)
option(J715_STATIC_T8132_NO_HVC "Use J715 static T8132 DVFS profile with fanless P/E-core caps and zero EL2 HVC" ON)
option(J715_T8132_AUDIO "Enable J715/T8132 audio board profile (0x2E) with in-kernel SpeakerGuard v2" ON)

if(J715_BUILD_DRIVERS)
    list(APPEND CMAKE_MODULE_PATH "${CMAKE_SOURCE_DIR}/cmake")
    include(WdkDiscovery)
    include(WdkDriver)
    j715_discover_wdk()

    # -------------------------------------------------------------------------
    # 1. AppleCpuFreqPep — CPU Frequency Scaling & Thermal/OCP Protection (T8132 v3)
    # -------------------------------------------------------------------------
    set(_cpufreq_defs POOL_NX_OPTIN=1)
    if(J715_STATIC_T8132_NO_HVC)
        list(APPEND _cpufreq_defs J715_STATIC_T8132_NO_HVC=1)
    endif()
    add_wdk_arm64_driver(AppleCpuFreqPep
        USE_PEP USE_GENERAL_REGS_ONLY USE_INTEGRITYCHECK
        ENTRY DriverEntry
        SOURCES
            drivers/AppleCpuFreqPep/AppleCpuFreqCore.c
            drivers/AppleCpuFreqPep/AppleCpuFreqPep.c
        INCLUDES
            drivers/AppleCpuFreqPep
            common/adt
            include
        DEFINES ${_cpufreq_defs}
        LIBS wdmsec.lib
        EXTRA_CFLAGS /O2 /Z7
    )

    # -------------------------------------------------------------------------
    # 2. AppleAopAudio — J715/T8132 Audio + ACX 1.1 + In-Kernel SpeakerGuard v2
    # -------------------------------------------------------------------------
    set(_audio_defs NTASI_SPKSAFE_OUTPUT_AUTHORISED=1)
    if(J715_T8132_AUDIO)
        list(APPEND _audio_defs J715_T8132_AUDIO=1)
    endif()
    add_wdk_arm64_driver(AppleAopAudio
        USE_KMDF USE_ACX
        ENTRY FxDriverEntry
        INF_IN "${CMAKE_SOURCE_DIR}/drivers/AppleAopAudio/AppleAopAudio.inx"
        INF_OUT_NAME "AppleAopAudio.inf"
        MAJOR 0 MINOR 1
        SOURCES
            drivers/AppleAopAudio/AppleAopAudioCore.c
            drivers/AppleAopAudio/AppleAopAfkCore.c
            drivers/AppleAopAudio/AppleAopBootCore.c
            drivers/AppleAopAudio/AppleAopCaptureCore.c
            drivers/AppleAopAudio/AppleAopT8152Core.c
            drivers/AppleAopAudio/AppleAopT8142Core.c
            drivers/AppleAopAudio/AppleAopT8152Hw.c
            drivers/AppleAopAudio/AppleAopT8152Acx.c
            drivers/AppleAopAudio/AppleAopHw.c
            drivers/AppleAopAudio/AppleAopAcx.c
            drivers/AppleAopAudio/AppleAopAudio.c
            drivers/AppleI2c/AppleI2cCore.c
            drivers/AppleRtkit/AppleAscCore.c
            drivers/AppleRtkit/AppleRtkitCore.c
            drivers/AppleMcaAudio/AppleAdmacCore.c
            drivers/AppleMcaAudio/AppleTas2764Core.c
            drivers/AppleMcaAudio/AppleCs42l84Core.c
            drivers/AppleMcaAudio/AppleSpeakerSafetyCore.c
            drivers/AppleMcaAudio/AppleMcaSgv2Core.c
        INCLUDES
            drivers/AppleAopAudio
            drivers/AppleI2c
            drivers/AppleRtkit
            drivers/AppleMcaAudio
        DEFINES ${_audio_defs}
    )

    # -------------------------------------------------------------------------
    # 3. AppleMtpHid — Built-in Keyboard & Force Touch Trackpad
    # -------------------------------------------------------------------------
    add_wdk_arm64_driver(AppleMtpHid
        USE_KMDF
        ENTRY FxDriverEntry
        INF_IN "${CMAKE_SOURCE_DIR}/drivers/AppleMtpHid/AppleMtpHid.inx"
        INF_OUT_NAME "AppleMtpHid.inf"
        MAJOR 0 MINOR 2
        SOURCES
            drivers/AppleMtpHid/AppleDockChannel.c
            drivers/AppleMtpHid/AppleKeyboardFn.c
            drivers/AppleMtpHid/AppleMtpBootstrap.c
            drivers/AppleMtpHid/AppleMtpHid.c
            drivers/AppleMtpHid/AppleMtpHidDriver.c
            drivers/AppleMtpHid/AppleMtpProtocol.c
            drivers/AppleMtpHid/AppleMtpScmTransport.c
            drivers/AppleMtpHid/AppleMtpStream.c
            drivers/AppleMtpHid/AppleTrackpadHaptics.c
            drivers/AppleSpiHid/AppleTrackpadMouse.c
            drivers/AppleSpiHid/AppleTrackpadPrecision.c
        INCLUDES
            drivers/AppleMtpHid
            drivers/AppleSpiHid
        LIBS vhfkm.lib
    )

    # -------------------------------------------------------------------------
    # 4. AppleSmc — System Management Controller (Mailbox + RTKit)
    # -------------------------------------------------------------------------
    add_wdk_arm64_driver(AppleSmc
        USE_KMDF
        ENTRY FxDriverEntry
        INF_IN "${CMAKE_SOURCE_DIR}/drivers/AppleSmc/AppleSmc.inx"
        INF_OUT_NAME "AppleSmc.inf"
        SOURCES
            drivers/AppleSmc/AppleSmc.c
            drivers/AppleSmc/AppleSmcCore.c
            drivers/AppleSmc/AppleSmcHw.c
            drivers/AppleSmc/AppleSmcSessionCore.c
            drivers/AppleRtkit/AppleAscCore.c
            drivers/AppleRtkit/AppleRtkitCore.c
        INCLUDES
            drivers/AppleSmc
            drivers/AppleRtkit
    )

    # -------------------------------------------------------------------------
    # 5. AppleSmcGpio — SMC GPIO Controller (SMCG)
    # -------------------------------------------------------------------------
    add_wdk_arm64_driver(AppleSmcGpio
        USE_KMDF
        ENTRY FxDriverEntry
        INF_IN "${CMAKE_SOURCE_DIR}/drivers/AppleSmcGpio/AppleSmcGpio.inx"
        INF_OUT_NAME "AppleSmcGpio.inf"
        SOURCES
            drivers/AppleSmcGpio/AppleSmcGpio.c
            drivers/AppleSmcGpio/AppleSmcGpioCore.c
            drivers/AppleSmcGpio/AppleSmcGpioHw.c
            drivers/AppleSmcGpio/AppleSmcGpioSession.c
            drivers/AppleSmc/AppleSmcCore.c
            drivers/AppleRtkit/AppleAscCore.c
            drivers/AppleRtkit/AppleRtkitCore.c
            drivers/AppleAgxGpu/cores/agx-dsd-core/agx_dsd.c
        INCLUDES
            drivers/AppleSmcGpio
            drivers/AppleSmc
            drivers/AppleRtkit
            drivers/AppleAgxGpu/cores/agx-dsd-core
        LIBS msgpioclxstub.lib
    )

    # -------------------------------------------------------------------------
    # 6. AppleSmcBattery — Battery Driver (BAT0 / NTAS0053)
    # -------------------------------------------------------------------------
    add_wdk_arm64_driver(AppleSmcBattery
        USE_KMDF
        ENTRY FxDriverEntry
        INF_IN "${CMAKE_SOURCE_DIR}/drivers/AppleSmcBattery/AppleSmcBattery.inx"
        INF_OUT_NAME "AppleSmcBattery.inf"
        SOURCES
            drivers/AppleSmcBattery/AppleSmcBattery.c
            drivers/AppleSmcBattery/AppleSmcBatteryCore.c
            drivers/AppleSmcBattery/AppleSmcBatteryLink.c
            drivers/AppleSmcBattery/AppleSmcBatteryPlan.c
        INCLUDES
            drivers/AppleSmcBattery
            drivers/AppleSmc
        LIBS battc.lib
    )

    # -------------------------------------------------------------------------
    # 7. AppleSmcSensors — Thermal, Power & Fan/Chassis Sensors
    # -------------------------------------------------------------------------
    add_wdk_arm64_driver(AppleSmcSensors
        USE_KMDF
        ENTRY FxDriverEntry
        INF_IN "${CMAKE_SOURCE_DIR}/drivers/AppleSmcSensors/AppleSmcSensors.inx"
        INF_OUT_NAME "AppleSmcSensors.inf"
        SOURCES
            drivers/AppleSmcSensors/AppleSmcSensors.c
            drivers/AppleSmcSensors/AppleSmcSensorsHid.c
        INCLUDES
            drivers/AppleSmcSensors
            drivers/AppleSmc
        LIBS oprghdlr.lib vhfkm.lib
    )

    # -------------------------------------------------------------------------
    # 8. AppleSmcButtons — Power Button & Lid Switch
    # -------------------------------------------------------------------------
    add_wdk_arm64_driver(AppleSmcButtons
        USE_KMDF
        ENTRY FxDriverEntry
        INF_IN "${CMAKE_SOURCE_DIR}/drivers/AppleSmcButtons/AppleSmcButtons.inx"
        INF_OUT_NAME "AppleSmcButtons.inf"
        SOURCES
            drivers/AppleSmcButtons/AppleSmcButtons.c
            drivers/AppleSmcButtons/AppleSmcButtonsCore.c
            drivers/AppleSmcButtons/AppleSmcButtonsHidCore.c
            drivers/AppleSmcButtons/AppleSmcButtonsHw.c
            drivers/AppleSmcButtons/AppleSmcButtonsLink.c
        INCLUDES
            drivers/AppleSmcButtons
            drivers/AppleSmc
            drivers/AuroraPlatformPower
        LIBS vhfkm.lib
    )

    # -------------------------------------------------------------------------
    # 9. AppleKbdBacklight — Keyboard Backlight (FPWM1 / KBL0)
    # -------------------------------------------------------------------------
    add_wdk_arm64_driver(AppleKbdBacklight
        USE_KMDF
        ENTRY FxDriverEntry
        INF_IN "${CMAKE_SOURCE_DIR}/drivers/AppleKbdBacklight/AppleKbdBacklight.inx"
        INF_OUT_NAME "AppleKbdBacklight.inf"
        SOURCES
            drivers/AppleKbdBacklight/AppleKbdBacklight.c
            drivers/AppleKbdBacklight/AppleKbdBacklightCore.c
            drivers/AppleKbdBacklight/AppleKbdBacklightLampArray.c
            drivers/ApplePmgr/ApplePmgrCore.c
        INCLUDES
            drivers/AppleKbdBacklight
            drivers/ApplePmgr
        LIBS vhfkm.lib
    )

    # -------------------------------------------------------------------------
    # 10. AppleDart — Apple DART IOMMU
    # -------------------------------------------------------------------------
    add_wdk_arm64_driver(AppleDart
        USE_KMDF
        ENTRY FxDriverEntry
        INF_IN "${CMAKE_SOURCE_DIR}/drivers/AppleDart/AppleDart.inx"
        INF_OUT_NAME "AppleDart.inf"
        SOURCES
            drivers/AppleDart/AppleDart.c
            drivers/AppleDart/AppleDartAcpiDiscoveryCore.c
            drivers/AppleDart/AppleDartCore.c
            drivers/AppleDart/AppleDartRuntimeCore.c
            drivers/AppleDart/AppleDartT8110DomainCore.c
            drivers/AppleDart/AppleDartWirelessCore.c
            drivers/AppleDart/AppleDartWirelessHandoffCore.c
            drivers/AppleDart/AppleDartClientServer.c
            drivers/AppleDart/AppleDartClientTableCore.c
            drivers/AppleBcmCommon/AppleDartClientAbi.c
        INCLUDES
            drivers/AppleDart
            drivers/AppleBcmCommon
    )

    # -------------------------------------------------------------------------
    # 11. ApplePcie — Apple PCIe Root Complex (for BCM4388 Wi-Fi/BT)
    # -------------------------------------------------------------------------
    add_wdk_arm64_driver(ApplePcie
        USE_KMDF
        ENTRY FxDriverEntry
        INF_IN "${CMAKE_SOURCE_DIR}/drivers/ApplePcie/ApplePcie.inx"
        INF_OUT_NAME "ApplePcie.inf"
        SOURCES
            drivers/ApplePcie/ApplePcie.c
            drivers/ApplePcie/ApplePcieCore.c
        INCLUDES
            drivers/ApplePcie
        DEFINES APPLE_PCIE_ENABLE_DIAGNOSTICS=0
    )

    # -------------------------------------------------------------------------
    # 12. AppleBcmWifi — Broadcom BCM4388 Wi-Fi (WiFiCx 1.2 / NetAdapterCx 2.5)
    # -------------------------------------------------------------------------
    add_wdk_arm64_driver(AppleBcmWifi
        USE_KMDF
        ENTRY FxDriverEntry
        INF_IN "${CMAKE_SOURCE_DIR}/drivers/AppleBcmWifi/AppleBcmWifi.inx"
        INF_OUT_NAME "AppleBcmWifi.inf"
        MAJOR 0 MINOR 150
        SOURCES
            drivers/AppleBcmWifi/AppleBcmWifi.c
            drivers/AppleBcmWifi/AppleBcmWifiCore.c
            drivers/AppleBcmWifi/AppleBcmWifiHardware.c
            drivers/AppleBcmWifi/AppleBcmWifiScanCore.c
            drivers/AppleBcmWifi/AppleBcmWifiWdi.c
            drivers/AppleBcmWifi/AppleBcmWifiWdiAlloc.cpp
            drivers/AppleBcmWifi/AppleBcmWifiSignedBoot.c
            drivers/AppleWifiCommon/WifiCountry.c
            drivers/AppleBcmCommon/AppleDartClientAbi.c
            drivers/AppleBcmCommon/AppleBcmDartClient.c
            drivers/AppleBcmCommon/AppleBcmMsiDiag.c
            drivers/AppleBcmCommon/AppleBcmInterruptDiag.c
        INCLUDES
            drivers/AppleBcmWifi
            drivers/AppleBcmCommon
            drivers/AppleWifiCommon
            "${J715_WDK_INC}/km/netcx/kmdf/adapter/${NETADAPTERCX_VERSION}"
            "${J715_SDK_INC}/shared/netcx/shared/1.0"
            "${J715_WDK_INC}/km/wificx/${WIFICX_VERSION}"
            "${J715_WDK_INC}/km/wlan/2.0"
            "${J715_WDK_INC}/km/dot11wdi"
        DEFINES
            NDIS_WDM=1
            NET_VERSION_MAJOR=2
            NET_VERSION_MINOR=5
            WIFI_VERSION_MAJOR=1
            WIFI_VERSION_MINOR=2
        LIBS
            "${J715_WDK_LIB_KM}/netcx/kmdf/adapter/${NETADAPTERCX_VERSION}/netadaptercxstub.lib"
            "${J715_WDK_LIB_KM}/wificx/${WIFICX_VERSION}/wificxstub.lib"
            ndis.lib
            ksecdd.lib
            "${J715_WDK_LIB_KM}/wlan/2.0/WificxTLVGenParse.lib"
    )

    # -------------------------------------------------------------------------
    # 13. AppleBcmBluetooth — Broadcom BCM4388 Bluetooth
    # -------------------------------------------------------------------------
    add_wdk_arm64_driver(AppleBcmBluetooth
        USE_KMDF
        ENTRY FxDriverEntry
        INF_IN "${CMAKE_SOURCE_DIR}/drivers/AppleBcmBluetooth/AppleBcmBluetooth.inx"
        INF_OUT_NAME "AppleBcmBluetooth.inf"
        SOURCES
            drivers/AppleBcmBluetooth/AppleBcmBluetooth.c
            drivers/AppleBcmBluetooth/AppleBcmBluetoothCore.c
            drivers/AppleBcmBluetooth/AppleBcmBluetoothOtp.c
            drivers/AppleBcmBluetooth/AppleBcmBluetoothManifest.c
            drivers/AppleBcmBluetooth/AppleBcmBluetoothTelemetry.c
            drivers/AppleBcmCommon/AppleBcmRing.c
            drivers/AppleBcmCommon/AppleDartClientAbi.c
            drivers/AppleBcmCommon/AppleBcmDartClient.c
            drivers/AppleBcmCommon/AppleBcmMsiDiag.c
            drivers/AppleBcmCommon/AppleBcmInterruptDiag.c
        INCLUDES
            drivers/AppleBcmBluetooth
            drivers/AppleBcmCommon
    )

    # -------------------------------------------------------------------------
    # 14. AppleLidAngle — Lid Angle Sensor (Sleep / Clamshell Policy)
    # -------------------------------------------------------------------------
    add_wdk_arm64_driver(AppleLidAngle
        USE_KMDF
        ENTRY FxDriverEntry
        INF_IN "${CMAKE_SOURCE_DIR}/drivers/AppleLidAngle/AppleLidAngle.inx"
        INF_OUT_NAME "AppleLidAngle.inf"
        SOURCES
            drivers/AppleLidAngle/AppleLidAngle.c
            drivers/AppleLidAngle/AppleLidAngleCore.c
            drivers/AppleLidAngle/AppleLidAngleHidCore.c
            drivers/AppleLidAngle/AppleLidAngleHw.c
            drivers/AppleAopAudio/AppleAopAfkCore.c
            drivers/AppleAopAudio/AppleAopAudioCore.c
            drivers/AppleAopAudio/AppleAopBootCore.c
            drivers/AppleDart/AppleDartCore.c
            drivers/AppleDart/AppleDartMultiCore.c
            drivers/AppleDart/AppleDartRuntimeCore.c
            drivers/AppleDart/AppleDartT8110DomainCore.c
            drivers/AppleRtkit/AppleAscCore.c
            drivers/AppleRtkit/AppleRtkitCore.c
        INCLUDES
            drivers/AppleLidAngle
            drivers/AppleAopAudio
            drivers/AppleDart
            drivers/AppleRtkit
            drivers/AuroraPlatformPower
        LIBS vhfkm.lib
    )

    # -------------------------------------------------------------------------
    # 15. AppleAgxWddm — Apple M4 G16G WDDM 2.4 + Direct DCP Unified Miniport
    # -------------------------------------------------------------------------
    set(_agx_display_embedded
        drivers/AppleDisplay/AppleDisplay.c
        drivers/AppleDisplay/AppleDisplayAsync.c
        drivers/AppleDisplay/AppleDisplayInterfaces.c
    )
    set_source_files_properties(${_agx_display_embedded} PROPERTIES
        COMPILE_DEFINITIONS "APPLE_DISPLAY_EMBEDDED_LIBRARY=1"
    )
    add_wdk_arm64_driver(AppleAgxWddm
        USE_WDDM USE_STRICT_ALIGN
        ENTRY DriverEntry
        INF_IN "${CMAKE_SOURCE_DIR}/drivers/AppleAgxWddm/AppleAgxWddmJ715Unified.inx"
        INF_OUT_NAME "AppleAgxWddmJ715Unified.inf"
        MAJOR 0 MINOR 9
        SOURCES
            drivers/AppleAgxWddm/km/AppleAgxWddm.c
            drivers/AppleAgxWddm/km/AppleAgxWddmCaps.c
            drivers/AppleAgxWddm/km/AppleAgxWddmCompletion.c
            drivers/AppleAgxWddm/km/AppleAgxWddmContext.c
            drivers/AppleAgxWddm/km/AppleAgxWddmDevice.c
            drivers/AppleAgxWddm/km/AppleAgxWddmDisplay.c
            drivers/AppleAgxWddm/km/AppleAgxWddmDirectBinding.c
            drivers/AppleAgxWddm/km/AppleAgxWddmEscape.c
            drivers/AppleAgxWddm/km/AppleAgxWddmFirmware.c
            drivers/AppleAgxWddm/km/AppleAgxWddmUnifiedGpu.c
            drivers/AppleAgxWddm/km/AppleAgxWddmUnified.c
            drivers/AppleAgxWddm/core/agxw_unified_resources.c
            drivers/AppleAgxWddm/core/agxw_unified_admission.c
            drivers/AppleAgxWddm/core/agxw_unified_noprod.c
            drivers/AppleAgxWddm/core/agxw_unified_cadence.c
            drivers/AppleAgxWddm/km/AppleAgxWddmUnifiedRender.c
            drivers/AppleAgxWddm/km/AppleAgxWddmHardware.c
            drivers/AppleAgxWddm/km/AppleAgxWddmHwSched.c
            drivers/AppleAgxWddm/km/AppleAgxWddmMemory.c
            drivers/AppleAgxWddm/km/AppleAgxWddmMemoryPool.c
            drivers/AppleAgxWddm/km/AppleAgxWddmMemoryCdd.c
            drivers/AppleAgxWddm/km/AppleAgxWddmPaging.c
            drivers/AppleAgxWddm/km/AppleAgxWddmPagingTwins.c
            drivers/AppleAgxWddm/km/AppleAgxWddmProcess.c
            drivers/AppleAgxWddm/km/AppleAgxWddmProbe.c
            drivers/AppleAgxWddm/km/AppleAgxWddmProfile.c
            drivers/AppleAgxWddm/km/AppleAgxWddmQueue.c
            drivers/AppleAgxWddm/km/AppleAgxWddmRecovery.c
            drivers/AppleAgxWddm/km/AppleAgxWddmRender.c
            drivers/AppleAgxWddm/km/AppleAgxWddmRtkit.c
            drivers/AppleAgxWddm/km/AppleAgxWddmSubmit.c
            drivers/AppleAgxWddm/km/AppleAgxWddmSubmitSync.c
            drivers/AppleAgxWddm/km/AppleAgxWddmUat.c
            drivers/AppleAgxWddm/core/agxw_barrier_elision.c
            drivers/AppleAgxWddm/core/agxw_backing_pool.c
            drivers/AppleAgxWddm/core/agxw_contract.c
            drivers/AppleAgxWddm/core/agxw_completion.c
            drivers/AppleAgxWddm/core/agxw_clock.c
            drivers/AppleAgxWddm/core/agxw_cdd_copy.c
            drivers/AppleAgxWddm/core/agxw_dma_copy.c
            drivers/AppleAgxWddm/core/agxw_context.c
            drivers/AppleAgxWddm/core/agxw_context0.c
            drivers/AppleAgxWddm/core/agxw_direct_binding.c
            drivers/AppleAgxWddm/core/agxw_firmware.c
            drivers/AppleAgxWddm/core/agxw_hardware.c
            drivers/AppleAgxWddm/core/agxw_history.c
            drivers/AppleAgxWddm/core/agxw_lifecycle.c
            drivers/AppleAgxWddm/core/agxw_kernel_uat.c
            drivers/AppleAgxWddm/core/agxw_agx3_graph.c
            drivers/AppleAgxWddm/core/agxw_agx3_boot.c
            drivers/AppleAgxWddm/core/agxw_g15_boot.c
            drivers/AppleAgxWddm/core/agxw_g14_v27_2_boot.c
            drivers/AppleAgxWddm/core/agxw_g18_uma.c
            drivers/AppleAgxWddm/core/agxw_g18_compute.c
            drivers/AppleAgxWddm/core/agxw_g18_render.c
            drivers/AppleAgxWddm/core/agxw_g18_boot.c
            drivers/AppleAgxWddm/core/agxw_g16x_boot.c
            drivers/AppleAgxWddm/core/agxw_agx3_render.c
            drivers/AppleAgxWddm/core/agxw_agx3_sksm.c
            drivers/AppleAgxWddm/core/agxw_agx3_bundle.c
            drivers/AppleAgxWddm/core/agxw_agx3_job.c
            drivers/AppleAgxWddm/core/agxw_g15_job.c
            drivers/AppleAgxWddm/core/agxw_g14_v27_2_job.c
            drivers/AppleAgxWddm/core/agxw_g18_job.c
            drivers/AppleAgxWddm/core/agxw_g16x_job.c
            drivers/AppleAgxWddm/core/agxw_agx3_mc.c
            drivers/AppleAgxWddm/core/agxw_agx3_translate.c
            drivers/AppleAgxWddm/core/agxw_agx3_compute.c
            drivers/AppleAgxWddm/core/agxw_agx3_refusal.c
            drivers/AppleAgxWddm/core/agxw_agx3_params.c
            drivers/AppleAgxWddm/core/agxw_agx3_pmc.c
            drivers/AppleAgxWddm/core/agxw_kernel_policy.c
            drivers/AppleAgxWddm/core/agxw_memory.c
            drivers/AppleAgxWddm/core/agxw_paging.c
            drivers/AppleAgxWddm/core/agxw_queue.c
            drivers/AppleAgxWddm/core/agxw_render.c
            drivers/AppleAgxWddm/core/agxw_resources.c
            drivers/AppleAgxWddm/core/agxw_scanout.c
            drivers/AppleAgxWddm/core/agxw_startmode.c
            drivers/AppleAgxWddm/core/agxw_submit.c
            drivers/AppleAgxWddm/core/agxw_submit_resolution.c
            drivers/AppleAgxWddm/core/agxw_tdr_policy.c
            drivers/AppleAgxWddm/core/agxw_uat_backend.c
            drivers/AppleAgxWddm/core/agxw_vm.c
            drivers/AppleAgxWddm/core/agxw_profile.c
            drivers/AppleAgxGpu/cores/agx-bo-backing-core/agx_bo_backing.c
            drivers/AppleAgxGpu/cores/agx-recovery-core/agx_recovery.c
            drivers/AppleAgxGpu/cores/agx-uat-core/agx_uat.c
            drivers/AppleAgxGpu/cores/agx-resource-core/agx_resource.c
            drivers/AppleAgxGpu/cores/agx-carveout-core/agx_carveout.c
            drivers/AppleAgxGpu/cores/apple-pmgr-core/apple_pmgr.c
            drivers/AppleAgxGpu/cores/agx-rtkit-transport-core/agx_rtkit_transport.c
            drivers/AppleAgxGpu/cores/agx-initdata-core/agx_initdata.c
            drivers/AppleAgxGpu/cores/agx-dsd-core/agx_dsd.c
            drivers/AppleAgxGpu/cores/agx-hwdata-iomap-core/agx_hwdata_iomap.c
            drivers/AppleAgxGpu/cores/agx-cmdstream-core/agx_cmdstream.c
            drivers/AppleAgxGpu/cores/agx-cmdstream-core/agx_heap.c
            drivers/AppleAgxGpu/cores/agx-cmdstream-core/agx_heap_set.c
            drivers/AppleAgxGpu/cores/agx-cmdstream-core/agx_queue.c
            drivers/AppleAgxGpu/cores/agx-cmdstream-core/agx_queue_backing.c
            drivers/AppleAgxGpu/cores/agx-cmdstream-core/agx_buffer_backing.c
            drivers/AppleAgxGpu/cores/agx-cmdstream-core/agx_buffer_growth.c
            drivers/AppleAgxGpu/cores/agx-cmdstream-core/agx_buffer_slot.c
            drivers/AppleAgxGpu/cores/agx-cmdstream-core/agx_queue_tpc.c
            drivers/AppleAgxGpu/cores/agx-cmdstream-core/agx_event_backing.c
            drivers/AppleAgxGpu/cores/agx-cmdstream-core/agx_submission_owner.c
            drivers/AppleAgxGpu/cores/agx-cmdstream-core/agx_event_drain.c
            drivers/AppleAgxGpu/cores/agx-cmdstream-core/agx_event_completion.c
            drivers/AppleAgxGpu/cores/agx-cmdstream-core/agx_submit_plan.c
            drivers/AppleAgxGpu/cores/agx-cmdstream-core/agx_submission_memory.c
            drivers/AppleAgxGpu/cores/agx-cmdstream-core/agx_submission_bindings.c
            drivers/AppleAgxGpu/cores/agx-cmdstream-core/agx_submission_materialize.c
            drivers/AppleAgxGpu/cores/agx-cmdstream-core/agx_submission_ring.c
            drivers/AppleAgxGpu/cores/agx-cmdstream-core/agx_submission_ring_publish.c
            drivers/AppleAgxGpu/cores/agx-cmdstream-core/agx_channel_publish.c
            drivers/AppleAgxGpu/cores/agx-cmdstream-core/agx_notifier_threshold.c
            drivers/AppleAgxGpu/cores/agx-cmdstream-core/agx_transport_commit.c
            drivers/AppleAgxGpu/cores/agx-cmdstream-core/agx_publication_coordinator.c
            drivers/AppleAgxGpu/cores/agx-cmdstream-core/agx_vm_heap.c
            drivers/AppleAgxGpu/cores/agx-cmdstream-core/agx_compute_work.c
            drivers/AppleAgxGpu/cores/agx-cmdstream-core/agx_render_work.c
            drivers/AppleAgxGpu/cores/agx-time-core/agx_time.c
            drivers/AppleAgxGpu/src/portable/agxkmd_t6020_params.c
            drivers/AppleDart/AppleDartCore.c
            drivers/AppleDart/AppleDartHandoffCore.c
            drivers/AppleDart/AppleDartInheritedLookupCore.c
            drivers/AppleDart/AppleDartT8110HandoffMmioCore.c
            drivers/AppleDcp/AppleDcpRtkitTransportCore.c
            drivers/AppleDcp/AppleDcpAfkTransportCore.c
            drivers/AppleDcp/AppleDcpIbootCore.c
            drivers/AppleDcp/AppleDcpIbootPolicyCore.c
            drivers/AppleDcp/AppleDcpIbootRuntimeCore.c
            drivers/AppleDcp/AppleDcpServiceCore.c
            drivers/AppleDcp/AppleDcpDcpepCore.c
            drivers/AppleDcp/AppleDcpDcpepRuntimeCore.c
            drivers/AppleDcp/AppleDcpIomfbCore.c
            drivers/AppleDisplay/AppleDisplayDartPlatform.c
            drivers/AppleDisplay/AppleDisplayDcpPlatform.c
            drivers/AppleDisplay/AppleDisplayDcpResourceCore.c
            drivers/AppleDisplay/AppleDisplayRtkitPlatform.c
            drivers/AppleDisplay/AppleDisplayBrightnessCore.c
            drivers/AppleDisplay/AppleDisplayCursorCore.c
            drivers/AppleDisplay/AppleDisplayIomfbModeCore.c
            drivers/AppleDisplay/AppleDisplayModeCore.c
            drivers/AppleDisplay/AppleDisplayEdidCore.c
            drivers/AppleDisplay/AppleDisplayPresentCore.c
            drivers/AppleDisplay/AppleDisplayScanoutMapCore.c
            drivers/AppleDisplay/AppleDisplayScanoutStateCore.c
            drivers/AppleDisplay/AppleDisplaySwapCore.c
            drivers/AppleDisplay/AppleDisplayTransactionCore.c
            drivers/AppleDisplay/AppleDisplayIsrCore.c
            drivers/AppleDart/AppleDartX1n1Core.c
            drivers/AppleDart/AppleDartX1n1Platform.c
            drivers/AppleDcp/AppleDcpIomfbV27Core.c
            drivers/AppleDcp/AppleDcpIomfbV26Core.c
            drivers/AppleDcp/AppleDcpIomfbV26ClientCore.c
            drivers/AppleDcp/AppleDcpSystemV26Core.c
            drivers/AppleRtkit/AppleAfkCore.c
            drivers/AppleRtkit/AppleAfkRuntimeCore.c
            drivers/AppleRtkit/AppleAscCore.c
            drivers/AppleRtkit/AppleRtkitCore.c
            drivers/AppleRtkit/AppleRtkitRuntimeCore.c
            drivers/AppleDisplay/AppleDisplayDirectCore.c
            drivers/AppleDisplay/AppleDisplayDirectPlatform.c
            drivers/AppleDisplay/AppleDisplayDirectSessionCore.c
            drivers/AppleDisplay/AppleDisplayDirectScanoutCore.c
            drivers/AppleDisplay/AppleDisplayDirectSessionPlatform.c
            drivers/AppleDisplay/AppleDisplayDirectDmmCore.c
            ${_agx_display_embedded}
        INCLUDES
            drivers/AppleAgxWddm/core
            drivers/AppleAgxWddm/km
            drivers/AppleAgxGpu/cores/agx-uat-core
            drivers/AppleAgxGpu/cores/agx-resource-core
            drivers/AppleAgxGpu/cores/agx-carveout-core
            drivers/AppleAgxGpu/cores/apple-pmgr-core
            drivers/AppleAgxGpu/cores/agx-rtkit-transport-core
            drivers/AppleAgxGpu/cores/agx-initdata-core
            drivers/AppleAgxGpu/cores/agx-dsd-core
            drivers/AppleAgxGpu/cores/agx-hwdata-iomap-core
            drivers/AppleAgxGpu/cores/agx-cmdstream-core
            drivers/AppleAgxGpu/cores/agx-time-core
            drivers/AppleAgxGpu/cores/agx-bo-backing-core
            drivers/AppleAgxGpu/cores/agx-recovery-core
            drivers/AppleAgxGpu/cores/kmd-uapi-core
            drivers/AppleAgxGpu/src/portable
            drivers/AppleRtkit
            drivers/AppleDart
            drivers/AppleDcp
            drivers/AppleDisplay
        DEFINES
            APPLE_DISPLAY_DIRECT_SESSION=1
            APPLE_DISPLAY_DIRECT_BURST=0
            POOL_NX_OPTIN=1
        EXTRA_CFLAGS /std:c11 /O2
    )
endif()

if(J715_BUILD_HOST_TESTS)
    enable_testing()
    set(CMAKE_C_STANDARD 11)

    # Portable host test: SpeakerGuard v2 safety core
    if(EXISTS "${CMAKE_SOURCE_DIR}/drivers/AppleMcaAudio/tests/AppleSpeakerSafetyCoreTests.c")
        add_executable(test_speaker_safety
            drivers/AppleMcaAudio/tests/AppleSpeakerSafetyCoreTests.c
            drivers/AppleMcaAudio/AppleSpeakerSafetyCore.c
            drivers/AppleMcaAudio/AppleTas2764Core.c
        )
        target_include_directories(test_speaker_safety PRIVATE drivers/AppleMcaAudio)
        if(UNIX AND NOT APPLE)
            target_link_libraries(test_speaker_safety PRIVATE m)
        endif()
        add_test(NAME SpeakerSafetyCore COMMAND test_speaker_safety)
    endif()

    # Portable host test: J715 / T8132 AOP Audio core
    if(EXISTS "${CMAKE_SOURCE_DIR}/drivers/AppleAopAudio/tests/AppleAopAudioCoreTests.c")
        add_executable(test_aop_audio_core
            drivers/AppleAopAudio/tests/AppleAopAudioCoreTests.c
            drivers/AppleAopAudio/AppleAopAudioCore.c
        )
        target_include_directories(test_aop_audio_core PRIVATE drivers/AppleAopAudio)
        add_test(NAME AppleAopAudioCore COMMAND test_aop_audio_core)
    endif()

    # Portable host test: SMC Battery core
    if(EXISTS "${CMAKE_SOURCE_DIR}/drivers/AppleSmcBattery/tests/AppleSmcBatteryCoreTests.c")
        add_executable(test_smc_battery_core
            drivers/AppleSmcBattery/tests/AppleSmcBatteryCoreTests.c
            drivers/AppleSmcBattery/AppleSmcBatteryCore.c
        )
        target_include_directories(test_smc_battery_core PRIVATE drivers/AppleSmcBattery drivers/AppleSmc)
        add_test(NAME AppleSmcBatteryCore COMMAND test_smc_battery_core)
    endif()

    # Portable host test: AGX3 / G16G Params (verifies T8132 HAL200 & VM_STATUS quirk)
    if(EXISTS "${CMAKE_SOURCE_DIR}/drivers/AppleAgxWddm/tests/AgxwAgx3ParamsTests.c")
        add_executable(test_agx3_params
            drivers/AppleAgxWddm/tests/AgxwAgx3ParamsTests.c
            drivers/AppleAgxWddm/core/agxw_agx3_params.c
        )
        target_include_directories(test_agx3_params PRIVATE drivers/AppleAgxWddm/core)
        add_test(NAME AgxwAgx3Params COMMAND test_agx3_params)
    endif()

    # Invariant & safety audit test (runs on every platform with Python 3)
    find_package(Python3 COMPONENTS Interpreter REQUIRED)
    add_test(NAME SafetyAndLicenseInvariants
        COMMAND "${Python3_EXECUTABLE}" "${CMAKE_SOURCE_DIR}/tools/check_invariants.py"
    )
endif()
