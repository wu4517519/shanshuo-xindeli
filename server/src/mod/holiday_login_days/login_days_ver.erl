%%----------------------------------------------------
%% 七日登录版本转换
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(login_days_ver).
-export([
    do/1
]).
-include("common.hrl").
-include("role.hrl").
-include("login_days.hrl").

do({m_login_days, Ver = 1, StatusList}) ->
    Type = 0,
    do({m_login_days, Ver + 1, StatusList, Type});
do(MLoginDays = #m_login_days{ver = ?login_days_ver}) ->
    {ok, MLoginDays};
do(MLoginDays) ->
    ?ERR("未知的旧数据:~w", [MLoginDays]),
    {ok, MLoginDays}.
