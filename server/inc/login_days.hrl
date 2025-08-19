%%%-------------------------------------------------------------------
%%% @author liwl <assistabc@qq.com>
%%% @copyright (C) 2017, liwl
%%% @doc
%%% 七日登录
%%% @end
%%% Created :  9 Aug 2017 by liwl <assistabc@qq.com>
%%%-------------------------------------------------------------------

%% 版本号
-define(login_days_ver, 2).

%% 状态
-define(login_days_status_not, 1).              % 不可领取
-define(login_days_status_act, 2).              % 可领取
-define(login_days_status_gain, 3).             % 已领取

%% 七天登录信息
-record(m_login_days, {
            %% 版本号
            ver = ?login_days_ver
            %% 登录状态列表
            , status_list = []
            , type = 0   %% 读取配置标识（0：读取旧的配置表数据  1:读取新的配置表数据）
           }
       ).
