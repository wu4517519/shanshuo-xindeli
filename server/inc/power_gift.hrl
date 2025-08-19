%%%-------------------------------------------------------------------
%%% @author liwl <assistabc@qq.com>
%%% @copyright (C) 2018, liwl
%%% @doc
%%% 战力礼包
%%% @end
%%% Created : 30 May 2018 by liwl <assistabc@qq.com>
%%%-------------------------------------------------------------------

%% 版本号
-define(power_gift_ver, 1).

%% 图标状态
-define(power_gift_label_none, 0).                  % 不显示标签
-define(power_gift_label_show, 1).                  % 显示标签
-define(power_gift_label_point, 2).                 % 红点

%% 礼物状态
-define(power_gift_stauts_none, 0).                 % 未领取
-define(power_gift_stauts_gain, 2).                 % 已领取

%% 等级好礼信息
-record(m_power_gift, {
            %% 版本号
            ver = ?power_gift_ver
            %% 礼物信息列表
            , gifts = []
           }
       ).

%% 等级礼物信息
-record(power_gift, {
            %% 战力礼包Id
            id = 0
            %% 状态
            , status = ?power_gift_stauts_none
           }
       ).
