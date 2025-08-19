Config = Config or {} 
Config.ItemData = Config.ItemData or {}

-- -------------------unit_start-------------------
Config.ItemData.data_get_data = function(key)
	return Config.ItemData1.data_unit(key) or Config.ItemData2.data_unit(key) or Config.ItemData3.data_unit(key) or Config.ItemData4.data_unit(key) or Config.ItemData5.data_unit(key) or Config.ItemData6.data_unit(key) or Config.ItemData7.data_unit(key) or Config.ItemData8.data_unit(key) or Config.ItemData9.data_unit(key) or Config.ItemData10.data_unit(key)
end

{{treasure_info}}
{{assets_id2label}}
{{assets_label2id}}
{{item_type}}
{{item_effect_type}}
{{item_sort}}
{{skill_item_list}}
{{holy_eqm_list}}
