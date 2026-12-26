// SPDX-License-Identifier: GPL-2.0-or-later
/*
 * Two firmware settings of the Acer Nitro ANV16-42 that the kernel's own
 * drivers don't offer: USB charging while the laptop is off, and turning the
 * keyboard light off after 30 seconds.
 *
 * NOT TESTED on hardware yet. The method numbers and values come from
 * Linuwu-Sense (GPL-2.0-or-later), https://github.com/0x7375646F/Linuwu-Sense,
 * where they work on other Nitro and Predator models.
 *
 * Reading comes first: a value this driver doesn't know is an error, and then
 * it refuses to write, because the firmware may mean something else by it.
 */
#include <linux/acpi.h>
#include <linux/dmi.h>
#include <linux/kstrtox.h>
#include <linux/module.h>
#include <linux/slab.h>
#include <linux/sysfs.h>
#include <linux/unaligned.h>
#include <linux/wmi.h>

#define SET_FUNCTION	1
#define GET_FUNCTION	2

#define USB_QUERY	0x4ULL
#define LIGHT_QUERY	0x88401ULL
#define LIGHT_ON	0x1E0000080000ULL
#define LIGHT_OFF	0x80000ULL

static bool force;
module_param(force, bool, 0444);
MODULE_PARM_DESC(force, "Load on models other than the Nitro ANV16-42");

/* Battery level where charging stops, and what the firmware answers for it */
static const struct { u8 percent; u64 value; } usb_levels[] = {
	{ 0, 0xA1F00 }, { 10, 0xA0F00 }, { 20, 0x140F00 }, { 30, 0x1E0F00 },
};

static int call(struct device *dev, u32 method, u64 in, u64 *out)
{
	__le64 arg = cpu_to_le64(in);
	struct acpi_buffer input = { sizeof(arg), &arg };
	struct acpi_buffer output = { ACPI_ALLOCATE_BUFFER, NULL };
	union acpi_object *obj;
	int ret = 0;

	if (ACPI_FAILURE(wmidev_evaluate_method(to_wmi_device(dev), 0, method, &input, &output)))
		return -EIO;

	obj = output.pointer;
	if (obj && obj->type == ACPI_TYPE_INTEGER)
		*out = obj->integer.value;
	else if (obj && obj->type == ACPI_TYPE_BUFFER && obj->buffer.length >= 8)
		*out = get_unaligned_le64(obj->buffer.pointer);
	else if (obj && obj->type == ACPI_TYPE_BUFFER && obj->buffer.length >= 4)
		*out = get_unaligned_le32(obj->buffer.pointer);
	else
		ret = -ENODATA;
	kfree(obj);
	return ret;
}

static int usb_get(struct device *dev)
{
	u64 value;
	int ret = call(dev, GET_FUNCTION, USB_QUERY, &value);

	if (ret)
		return ret;
	for (int i = 0; i < ARRAY_SIZE(usb_levels); i++)
		if (usb_levels[i].value == value)
			return usb_levels[i].percent;
	dev_warn_once(dev, "unknown USB charging value 0x%llx\n", value);
	return -EOPNOTSUPP;
}

static ssize_t usb_charging_show(struct device *dev, struct device_attribute *attr, char *buf)
{
	int level = usb_get(dev);

	return level < 0 ? level : sysfs_emit(buf, "%d\n", level);
}

static ssize_t usb_charging_store(struct device *dev, struct device_attribute *attr,
				  const char *buf, size_t count)
{
	u64 answer;
	u8 percent;
	int ret = kstrtou8(buf, 10, &percent);

	if (ret)
		return ret;
	ret = usb_get(dev);
	if (ret < 0)
		return ret;
	for (int i = 0; i < ARRAY_SIZE(usb_levels); i++) {
		if (usb_levels[i].percent != percent)
			continue;
		ret = call(dev, SET_FUNCTION, usb_levels[i].value | USB_QUERY, &answer);
		if (ret)
			return ret;
		return usb_get(dev) == percent ? count : -EIO;
	}
	return -EINVAL;
}
static DEVICE_ATTR_RW(usb_charging);

static int light_get(struct device *dev)
{
	u64 value;
	int ret = call(dev, GET_FUNCTION, LIGHT_QUERY, &value);

	if (ret)
		return ret;
	if (value == LIGHT_ON || value == LIGHT_OFF)
		return value == LIGHT_ON;
	dev_warn_once(dev, "unknown keyboard light value 0x%llx\n", value);
	return -EOPNOTSUPP;
}

static ssize_t keyboard_light_timeout_show(struct device *dev, struct device_attribute *attr, char *buf)
{
	int on = light_get(dev);

	return on < 0 ? on : sysfs_emit(buf, "%d\n", on);
}

static ssize_t keyboard_light_timeout_store(struct device *dev, struct device_attribute *attr,
					    const char *buf, size_t count)
{
	u64 answer;
	bool on;
	int ret = kstrtobool(buf, &on);

	if (ret)
		return ret;
	ret = light_get(dev);
	if (ret < 0)
		return ret;
	ret = call(dev, SET_FUNCTION, on ? 0x1E0000088402ULL : 0x88402ULL, &answer);
	if (ret)
		return ret;
	return light_get(dev) == on ? count : -EIO;
}
static DEVICE_ATTR_RW(keyboard_light_timeout);

static struct attribute *extras_attrs[] = {
	&dev_attr_usb_charging.attr,
	&dev_attr_keyboard_light_timeout.attr,
	NULL
};
ATTRIBUTE_GROUPS(extras);

static const struct dmi_system_id models[] = {
	{ .matches = { DMI_MATCH(DMI_SYS_VENDOR, "Acer"), DMI_MATCH(DMI_PRODUCT_NAME, "Nitro ANV16-42") } },
	{ }
};

static int extras_probe(struct wmi_device *wdev, const void *context)
{
	return force || dmi_check_system(models) ? 0 : -ENODEV;
}

static const struct wmi_device_id extras_ids[] = {
	{ "61EF69EA-865C-4BC3-A502-A0DEBA0CB531", NULL },
	{ }
};
MODULE_DEVICE_TABLE(wmi, extras_ids);

static struct wmi_driver extras_driver = {
	.driver = { .name = "nitrarchy-extras", .dev_groups = extras_groups },
	.id_table = extras_ids,
	.probe = extras_probe,
	.no_singleton = true,
};
module_wmi_driver(extras_driver);

MODULE_DESCRIPTION("Acer Nitro ANV16-42: USB charging when off and keyboard light timeout");
MODULE_LICENSE("GPL");
