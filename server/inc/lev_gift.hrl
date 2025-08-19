%%%-------------------------------------------------------------------
%%% @author liwl <assistabc@qq.com>
%%% @copyright (C) 2017, liwl
%%% @doc
%%% 等级礼包
%%% @end
%%% Created : 24 Aug 2017 by liwl <assistabc@qq.com>
%%%-------------------------------------------------------------------

%% 版本号
-define(lev_gift_ver, 1).
-define(star_gift_ver, 1).

%% 图标状态
-define(lev_gift_label_none, 0).                  % 不显示标签
-define(lev_gift_label_show, 1).                  % 显示标签
-define(lev_gift_label_point, 2).                 % 红点

%% 礼物状态
-define(lev_gift_stauts_none, 0).               % 不可领取
-define(lev_gift_stauts_reward, 1).             % 可领取
-define(lev_gift_stauts_finish, 2).             % 已领取等级

%% 等级好礼信息
-record(m_lev_gift, {
    %% 版本号
    ver = ?lev_gift_ver
    %% 礼物信息列表
    , gifts = []
}).

%% 星级限时礼包
-record(m_star_gift, {
    %% 版本号
    ver = ?star_gift_ver
    %% 下一id
    ,next_id = 1
    %% 礼物信息列表
    , gifts = []
}).