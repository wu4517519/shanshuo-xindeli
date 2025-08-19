%%%-------------------------------------------------------------------
%%% 特权
%%% @author yzq <741287960@qq.com>
%%%-------------------------------------------------------------------

%% 版本号
-define(m_privilege_ver, 1).                    % 角色特权版本号
-define(privilege_ver, 1).                      % 特权版本号
-define(privilege_gift_ver, 1).                 % 特权礼包版本号

%% 特权ID
-define(privilege_fast_combat, 1).     %% 快速作战
-define(privilege_shipping_purple, 2).          %% 远航紫色刷新
-define(privilege_shipping_orange, 3).          %% 远航橙色刷新
-define(privilege_element_temple, 4).           %% 元素神殿次数
-define(privilege_sprite_hatch, 5).             %% 精灵孵化器

%% 购买方式
-define(privilege_buy_rmb, 1).   %% 充值购买
-define(privilege_buy_gold, 2).  %% 钻石购买

%% 限购方式
-define(privilege_limit_forever, 0).   %% 永久限购
-define(privilege_limit_day, 1).       %% 日限购

-define(privilege_expire_null, 0).                %% 无过期
-define(privilege_expire_day, 1).                 %% 天数过期

%% 特权快速作战免费次数
-define(privilege_fast_combat_free_num, 2).

-define(privilege_shipping_purple_gift_id, 103).             %% 远航高级特权id
-define(privilege_shipping_orange_gift_id, 104).             %% 远航豪华特权id

%% 角色聊天数据
-record(m_privilege, {
            %% 版本号
            ver = ?m_privilege_ver
            %% 特权列表[#privilege{}]
            , list = []
            %% 特权礼包[]
            , gift = []
           }
       ).

%% 特权数据
-record(privilege, {
            %% 版本号
            ver = ?privilege_ver
            %% 基础Id
            , id = 0
            %% 过期时间
            , expire_time = 0
           }
       ).

%% 特权礼包数据
-record(privilege_gift, {
        %% 版本号
        ver = ?privilege_gift_ver
        %% 基础Id
        , id = 0
        %% 是否已购买
        , status = 0
        %% 购买日期
        , buy_time = 0
        %% 下次可购买时间
        , expire_time = 0
        }
    ).

%% 特权配置数据
-record(privilege_data, {
    %% 基础Id
    id = 0
    %% 名称
    , name = <<>>
    %% 支付方式
    , pay_type = 0
    %% 充值ID
    , charge_id = 0
    %% 消耗钻石
    , loss = 0
    %% 时效类型
    , limit_type = 0
    %% 过期时间
    , limit_day = 0
    %% 奖励内容
    , reward = []
    %% 等级限制
    , limit_lev = 0
}
).