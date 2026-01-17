.SUFFIXES:

ifeq ($(strip $(DEVKITARM)),)
$(error "Please set DEVKITARM in your environment. export DEVKITARM=<path to>devkitARM")
endif

ifeq ($(strip $(DEVKITPRO)),)
$(error "Please set DEVKITPRO in your environment. export DEVKITPRO=<path to>devkitPro")
endif

TARGET   := hw
BUILD    := build
SOURCES  := source
INCLUDES := include

ARCH := -march=armv5te -mtune=arm946e-s

CFLAGS   = -g -Wall -O2 -ffunction-sections -fdata-sections $(ARCH) $(INCLUDE) -DARM9
CXXFLAGS = $(CFLAGS) -fno-rtti -fno-exceptions
ASFLAGS  = -g $(ARCH) $(INCLUDE)
LDFLAGS   = -specs=ds_arm9.specs -g $(ARCH) -Wl,-Map,$(notdir $*.map)

LIBS := -lnds9

LIBDIRS := $(DEVKITPRO)/libnds \
           $(DEVKITPRO)/portlibs/nds \
           $(DEVKITPRO)/portlibs/armv5te \
           $(DEVKITPRO)/portlibs/armv4t

ifneq ($(BUILD),$(notdir $(CURDIR)))

export OUTPUT := $(CURDIR)/$(BUILD)/$(TARGET)

export VPATH := $(foreach dir,$(SOURCES),$(CURDIR)/$(dir))

export DEPSDIR := $(CURDIR)/$(BUILD)

CFILES := $(foreach dir,$(SOURCES),$(notdir $(wildcard $(dir)/*.c)))

export LD = $(CC)

export OFILES_SOURCES := $(CFILES:.c=.o)

export OFILES := $(OFILES_SOURCES)

export INCLUDE := $(foreach dir,$(INCLUDES),-iquote $(CURDIR)/$(dir)) \
                  $(foreach dir,$(LIBDIRS),-I$(dir)/include) \
                  -I$(CURDIR)/$(BUILD)

export LIBPATHS := $(foreach dir,$(LIBDIRS),-L$(dir)/lib)

.PHONY: $(BUILD) clean

$(BUILD):
	@mkdir -p $@
	@$(MAKE) --no-print-directory -C $(BUILD) -f $(CURDIR)/Makefile

clean:
	@rm -fr $(BUILD) $(TARGET).elf $(TARGET).nds $(foreach dir,$(SOURCES),$(dir)/*.o $(dir)/*.d)

else

$(OUTPUT).nds: $(OUTPUT).elf
$(OUTPUT).elf: $(OFILES)

-include $(DEPSDIR)/*.d

endif

include $(DEVKITARM)/ds_rules

ifeq ($(OS),Windows_NT)
ifneq (,$(wildcard $(DEVKITPRO)/msys2/usr/bin/bash.exe))
export SHELL := $(DEVKITPRO)/msys2/usr/bin/bash.exe
export PATH := $(DEVKITPRO)/msys2/usr/bin:$(PATH)
else ifneq (,$(wildcard $(DEVKITPRO)/msys/usr/bin/bash.exe))
export SHELL := $(DEVKITPRO)/msys/usr/bin/bash.exe
export PATH := $(DEVKITPRO)/msys/usr/bin:$(PATH)
endif
endif
