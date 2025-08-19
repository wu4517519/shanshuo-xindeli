%%----------------------------------------------------
%% 物品数据结构
%% @author yeahoo2000@gmail.com
%% @end
%%----------------------------------------------------

%% 物品版本号
-define(item_ver, 3).

%% 分享类型
-define(item_share_type_partner_artifact, 2). %% 穿戴在伙伴身上的神器
-define(item_share_type_partner_eqm, 4). %% 穿戴在伙伴身上的装备
%% 分享参数
-define(item_share_arg_partner_id, 1). %% 伙伴id

-define(item_is_assets(Bid), is_atom(Bid) orelse Bid < 1000).

%% 物品类型
-define(item_type_etc, 0).                       %% 其它，未归类
-define(item_type_partner_weapon, 1).            %% 伙伴武器
-define(item_type_partner_shoes, 2).             %% 伙伴鞋子
-define(item_type_partner_clothes, 3).           %% 伙伴衣服
-define(item_type_partner_hat, 4).               %% 伙伴帽子
-define(item_type_partner_artiface, 10).         %% 神器
-define(item_type_star_natal_1, 11).             %% 星命1
-define(item_type_star_natal_2, 12).             %% 星命2
-define(item_type_star_natal_3, 13).             %% 星命3
-define(item_type_star_natal_4, 14).             %% 星命4
-define(item_type_gemstone_1, 15).               %% 宝石类型1
-define(item_type_gemstone_2, 16).               %% 宝石类型2
-define(item_type_gemstone_3, 17).               %% 宝石类型3
-define(item_type_gemstone_4, 18).               %% 宝石类型4
-define(item_type_holy_spirit_1, 19).            %% 圣灵1
-define(item_type_holy_spirit_2, 20).            %% 圣灵2
-define(item_type_holy_spirit_3, 21).            %% 圣灵3
-define(item_type_holy_spirit_4, 22).            %% 圣灵4
-define(item_type_partner_earrings, 23).         %% 神装耳环
-define(item_type_partner_ring, 24).             %% 神装戒指
-define(item_type_partner_necklace, 25).         %% 神装项链
-define(item_type_partner_bracelet, 26).         %% 神装手镯
-define(item_type_week_card, 27).                %% 周卡
-define(item_type_hero_hun, 29).                 %% 英魂
-define(item_type_home_item, 30).                %% 家具
-define(item_type_pet_item, 31).                 %% 萌宠道具
-define(item_type_pet_hood, 32).                 %% 萌宠食物
-define(item_type_pet_spe, 33).                  %% 萌宠特产
-define(item_type_pet_card, 34).                 %% 萌宠明信片
-define(item_type_pet_diary, 35).                %% 萌宠日记
-define(item_type_sprite, 36).                   %% 精灵
-define(item_type_sprite_egg, 37).               %% 精灵蛋

%% 道具类型从100开始，item_type_xxx
-define(item_type_gift, 100).                    %% 礼包
-define(item_type_gift_chose, 101).              %% 自选礼包
-define(item_type_partner_chip, 102).            %% 伙伴碎片
-define(item_type_exchange_expire_gift, 103).    %% 商城时效礼包
-define(item_type_assets, 104).                  %% 产出资产

-define(item_type_numeric, 9999).                %% 数值类

-define(all_partner_eqm_type, [?item_type_partner_clothes, ?item_type_partner_hat, ?item_type_partner_weapon, ?item_type_partner_shoes]).
-define(all_star_natal_type, [?item_type_star_natal_1, ?item_type_star_natal_2, ?item_type_star_natal_3, ?item_type_star_natal_4]).
-define(all_gemstone_type, [?item_type_gemstone_1, ?item_type_gemstone_2, ?item_type_gemstone_3, ?item_type_gemstone_4]).
-define(all_holy_spirit_type, [?item_type_holy_spirit_1, ?item_type_holy_spirit_2, ?item_type_holy_spirit_3, ?item_type_holy_spirit_4]).
-define(all_partner_holy_eqm_type, [?item_type_partner_earrings, ?item_type_partner_ring, ?item_type_partner_necklace, ?item_type_partner_bracelet]).
-define(all_home_pet_out_type, [?item_type_pet_spe, ?item_type_pet_card, ?item_type_pet_diary]).

%% 物品品质定义
-define(quality_white,  0).     %% 白
-define(quality_green,  1).     %% 绿
-define(quality_blue,   2).     %% 蓝
-define(quality_purple, 3).     %% 紫
-define(quality_orange, 4).     %% 橙
-define(quality_red,    5).     %% 红

%% 物品工艺评级，craft_xxx
-define(craft_none, 0).         %% 无评级
-define(craft_good, 1).         %% 精良
-define(craft_excellent, 2).    %% 优秀
-define(craft_perfect, 3).      %% 完美
-define(craft_rebelling, 4).    %% 逆天

%% 物品使用方式定义
-define(item_use_not, 0).       %% 不能直接使用
-define(item_use_dec, 1).       %% 消耗
-define(item_use_can, 2).       %% 不消耗
-define(item_use_puton, 3).     %% 穿戴

%% 物品效果类型定义，item_effect_xxx
-define(item_effect_gold, 1).                %% 增加元宝
-define(item_effect_coin, 2).                %% 增加铜钱
-define(item_effect_exp, 3).                 %% 增加经验
-define(item_effect_partner_exp_all, 4).     %% 增加伙伴经验池
-define(item_effect_partner_chip, 5).        %% 增加伙伴碎片
-define(item_effect_add_buff, 6).            %% 加buff
-define(item_effect_add_partner, 7).         %% 获得伙伴
-define(item_effect_exchange_expire, 8).     %% 商城商品时效
-define(item_effect_energy, 9).              %% 增加体力
-define(item_effect_hero_soul, 10).          %% 将魂（神格）
-define(item_effect_pay, 11).                %% 充值
-define(item_effect_avatar, 12).             %% 头像框
-define(item_effect_say_frame, 13).          %% 聊天框
-define(item_effect_vip_exp, 14).            %% VIP经验
-define(item_effect_w_move, 18).             %% 迁城令
-define(item_effect_guild_mem_red_packet, 23). %% 联盟红包
-define(item_effect_honor, 25).                %% 激活称号
-define(item_effect_add_lev_partner, 27).      %% 获得指定等级英雄
-define(item_effect_activate_hallows, 28).     %% 激活圣器
-define(item_effect_partner_star, 29).          %% 英雄直升
-define(item_effect_partner_artifact, 30).    %% 符文星级
-define(item_effect_activate_privilege, 31).  %% 激活特权
-define(item_effect_activate_face, 32).  %% 激活特权
-define(item_effect_activate_week_card, 33).  %% 激活周卡
-define(item_effect_partner_skin, 34).   %% 激活皮肤
-define(item_effect_room_honor, 35).   %% 激活荣誉徽章

-define(item_effect_home_pet_evt_rio, 36).    %% 增加事件概率
-define(item_effect_home_pet_city_rio, 37).   %% 增加城市权重
-define(item_effect_home_pet_city_list, 38).  %% 出行城市列表
-define(item_effect_home_pet_add_photos, 39).  %% 激活明信片
-define(item_effect_home_pet_add_diarys, 40).  %% 激活日记
-define(item_effect_return_red_packet, 41).  %% 发送回归红包
-define(item_effect_home_id, 42).  %% 家园形象
-define(item_effect_planes_reply, 43).  %% 位面英雄恢复

%% 使用道具协议里的扩展参数定义
-define(item_use_extra_partner, 1).          %% 伙伴id

%% 过期类型定义，item_expire_xxx
-define(item_expire_null, 0).                %% 无过期
-define(item_expire_endtime, 1).             %% 获得起-过期分钟
-define(item_expire_enddate, 2).             %% 获得起-过期日期
-define(item_expire_starttime, 3).           %% 获得起-开启分钟
-define(item_expire_startdate, 4).           %% 获得起-开启日期
-define(item_expire_puton_endtime, 5).       %% 穿戴起-过期分钟
-define(item_expire_puton_enddate, 6).       %% 穿戴起-过期日期

%% 动态计算属性
-define(item_calc_attr_type, []).

%% 固定属性装备
-define(item_normal_attr_type, []).

%% 可替换装备类型
-define(item_swap_type, []).

%% 物品获得类型
-define(item_gain_type_to_bag, 1).          %% 进入背包
-define(item_gain_type_to_partner_eqm, 2).  %% 进入伙伴装备背包
-define(item_gain_type_to_partner_chip, ?item_gain_type_to_bag). %% 进入伙伴碎片背包，横版时，英雄碎片进入的是道具背包，客户端也有相应处理，为了不做太多改动，所以不单独设立新类型
-define(item_gain_type_to_assets, 4).       %% 资产数值类型
-define(item_gain_type_to_use, 5).          %% 直接使用
-define(item_gain_type_to_home_bag, 6).     %% 进入家园仓库
-define(item_gain_type_to_pet_bag, 7).      %% 进入萌宠背包
-define(item_gain_type_to_spec, 9).         %% 特殊背包
-define(item_gain_type_to_holiday, 10).      %% 活动背包

%% 购买途径
-define(item_buy_source_shop, 1).               %% 商场
-define(item_buy_source_market_gold, 2).        %% 金市
-define(item_buy_source_market_silver, 3).      %% 银市
-define(item_buy_source_npc, 4).                %% 普通（NPC）

%% 物品额外数据
-define(item_extra_artiface_skill_1, 1).         %% 神器技能1
-define(item_extra_artiface_skill_2, 2).         %% 神器技能2
-define(item_extra_artiface_skill_ref_1, 3).     %% 神器未保存的重置技能1
-define(item_extra_artiface_skill_ref_2, 4).     %% 神器未保存的重置技能2
-define(item_extra_market_price, 5).             %% 仙市价格
-define(item_extra_source, 6).                 %% 物品来源
-define(item_extra_assest, 7).                 %% 资产类型
-define(item_extra_artiface_skill_3, 8).         %% 神器技能3
-define(item_extra_artiface_skill_ref_3, 9).     %% 神器未保存的重置技能3
-define(item_extra_holy_eqm_actual_ref_time, 10).     %% 神装洗练次数
-define(item_extra_pet_item_use_count, 11).     %% 宠物装备可使用次数

-define(item_extra_artiface_skill_all, [?item_extra_artiface_skill_1, ?item_extra_artiface_skill_2, ?item_extra_artiface_skill_3]).     %% 所有额外参数技能
-define(item_extra_artiface_skill_ref, [?item_extra_artiface_skill_ref_1, ?item_extra_artiface_skill_ref_2, ?item_extra_artiface_skill_ref_3]).     %% 所有重铸未保存的技能

%% 物品额外数据值枚举
-define(item_extra_val_source_market_gold, 1).  %% 金币仙市
-define(item_extra_val_assest_gold, 2).         %% 金币

%% 物品data额外数据
-define(item_data_extra_gemstone, 101).           %% 宝石数据
-define(item_data_extra_artiface_attr, 102).      %% 重铸后未激活的属性
-define(item_data_extra_artiface_count, 103).     %% 重铸次数
-define(item_data_extra_holy_eqm_ref_time, 104).       %% 神装洗炼次数（用于刷新判断）
-define(item_data_extra_holy_eqm_ref_loss, 105).       %% 神装消耗资源

%% 基础物品数据结构
-record(item_base, {
        %% 物品基础ID
        id = 0                      :: non_neg_integer()
        %% 物品名称
        ,name = <<>>                :: bitstring()
        %% 物品类型，具体定义见上面的宏
        ,type = ?item_type_etc      :: non_neg_integer()
        %% 物品品质
        ,quality = ?quality_white   :: 0..4
        %% 最大堆叠数量
        ,overlap = 1                :: pos_integer()
        %% 物品的使用方式
        ,use_type = ?item_use_not   :: 0..4
        %% 物品获得类型
        ,gain_type = 0              :: non_neg_integer()
        %% 物品失效类型
        ,expire_type = ?item_expire_null :: non_neg_integer()
        %% 物品失效时间             %% 天数 | 具体日期 {Type, Time}
        ,expire_time = 0            :: non_neg_integer() | {{pos_integer(), pos_integer(), pos_integer()}, {non_neg_integer(), non_neg_integer(), non_neg_integer()}}
        %% 使用条件或穿戴条件，满足全部条件后才能使用或穿戴[#condition{}]
        ,condition = []             :: [tuple()]
        %% 使用效果
        ,effect = []                :: [tuple()]
        %% 物品穿戴属性#attr_base{}
        ,attr = []                  :: [tuple()]
        %% 价值
        ,value = []                 :: [tuple()]
        %% 等级
        ,lev = 0
        %% 职业
        ,career = 0
        %% 性别
        ,sex = 2
        %% 扩展数量
        ,ext = []
        %% 属性类型
        ,attr_type = 1              :: pos_integer()
        %% 装备阶数
        ,eqm_jie = 0
        %% 装备阶数
        ,add_num = 0
        %% 是否可分享
        ,can_share = 0
        %% 套装
        ,eqm_set = 0
        %% 可使用次数
        ,use_count = 0
    }
).

%% 角色物品数据结构
-record(item, {
        %% 物品版本号
        ver = ?item_ver             :: non_neg_integer()
        %% 物品ID
        ,id = 0                     :: non_neg_integer()
        %% 对应的基础物品数据
        ,base_id = 0                :: non_neg_integer()
        %% 是否绑定，?false: 未绑定，?true: 已绑定
        ,bind = 1                   :: 0 | 1
        %% 道具外观
        ,look_id = 0                %% 道具当前具有外观
        %% 物品类型
        ,type = ?item_type_etc      :: non_neg_integer()
        %% 物品品质
        ,quality = ?quality_white   :: 0..4
        %% 物品工艺评级
        ,craft =  ?craft_none       :: 0..5
        %% 品阶
        ,step = 0                   :: pos_integer()
        %% 堆叠数量
        ,quantity = 1               :: 0..250
        %% 在包裹中的位置
        ,pos = 0                    :: non_neg_integer()
        %% 物品过期类型
        ,expire_type = ?item_expire_null   :: 0..4
        %% 物品过期时间             %% unixtime
        ,expire_time = 0            :: non_neg_integer()
        %% 强化等级
        ,enchant = 0                :: integer()
        %% 强化失败
        ,fail_enchant = 0           :: non_neg_integer()
        %% 强化属性
        ,attr = []                  :: [tuple()]
        %% 主属性
        ,main_attr = []
        %% 附加属性
        ,extra_attr = []
        %% 基础评分
        ,score = 0
        %% 总评分
        ,all_score = 0
        %% 用于保存扩展数据，传给客户端一些显示用，格式:{类型?item_extra_xxx, 值, 字符串}
        ,extra = []                 :: [tuple()]
        %% 其它附加数据寄存，不会传给客户端 (宝石数据:{?item_data_extra_xxx, []})
        ,data = []                  :: [any()]
        ,price = 0                  %% 装备的价格会变
        %% 套装id
        ,set_id = 0                 :: pos_integer()
        %% 职业
        ,career = 0                 :: pos_integer()
        %% 宝石
        ,gemstones = []             :: list()
        %% 星命星数（设计初enchant用于保存命格星级 2018/9/10改版 新加star_lev保存星级）
        ,star_lev = 0               :: pos_integer()
        %% 星命命格突破次数
        ,break_count = 0            :: pos_integer()
        %% 神装额外属性{Pos, attr_id, val}
        ,holy_eqm_attr = []
    }
).

%% 道具生成参数
-record(item_make_args, {
          %% 道具BaseId
          base_id = 0
          %% 是否绑定，1：绑定，0：非绑定
          , bind = 0
          %% 数量
          , quantity = 0
          %% 阶数
          , step = 0
          %% 来源标识
          , flag = default_iflag
         }
       ).
