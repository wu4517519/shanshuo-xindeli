%%%-------------------------------------------------------------------
%%% @author liwl <assistabc@qq.com>
%%% @copyright (C) 2018, liwl
%%% @doc
%%% 角色认证相关模块
%%% @end
%%% Created : 24 Apr 2018 by liwl <assistabc@qq.com>
%%%-------------------------------------------------------------------

%% 防沉迷信息存储
-define(role_auth_adult_tab, role_auth_adult).
-define(role_auth_adult_tab_path, "dets/role_auth_adult.dets").

%% 身份认证
-define(role_auth_id_card_not, 0).   %% 未认证
-define(role_auth_id_card_child, 1). %% 未成年
-define(role_auth_id_card_adult, 2). %% 成年

%% 常量宏
-define(role_auth_env_adult, role_auth_env_adult).
-define(role_auth_adult_lev, 60).               % 防沉迷等级

%% 防沉迷配置信息
-record(role_auth_adult,
        {
         %% 渠道
         platform = <<>>
         %% 中文名
        , name = <<>>
         %% 未认证是否能充值
        , can_charge = 1
         %% 未成年是否限制充值
        , is_nonage = 0
         %% 未成年充值额度
        , charge_limit = 5000
         %% 是否开启防沉迷踢下线
        , is_wallow = 0
         %% 未成年踢下线时间（秒）
        , down_sec = 10800
         %% 充值未到账是否显示
        , is_show_phone = 0
         %% 联系信息
        , show_info = <<>>
         %% 是否发送充值邮件
        , is_mail = 0
         %% 是否收益减半
        , is_mid_exp = 0
         %% 是否针对60以下玩家
        , is_lev_60 = 0
        }
       ).
