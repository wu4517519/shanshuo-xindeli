Config = Config or {} 
Config.UnitData = Config.UnitData or {}

-- -------------------unit_start-------------------
Config.UnitData.data_unit = function(key)
	return Config.UnitData1.data_unit1(key) or Config.UnitData2.data_unit1(key) or Config.UnitData3.data_unit1(key)
	or Config.UnitData1.data_unit2(key) or Config.UnitData2.data_unit2(key) or Config.UnitData3.data_unit2(key)
end

{{button}}

