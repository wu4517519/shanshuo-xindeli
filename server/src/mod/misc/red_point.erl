%%----------------------------------------------------
%% 红点系列
%%
%% @author linguohui<576623536@qq.com>
%%----------------------------------------------------
-module(red_point).
-export([
    push/2
    ,point/2
    ,zero_flush/1
]).
-include("common.hrl").
-include("role.hrl").
-include("var.hrl").

%% @doc 0点时推送
-spec zero_flush(#role{}) -> {ok, #role{}}.
zero_flush(Role) ->
    push(Role, 10985),
    {ok, Role}.

%%推送协议
push(Role, Code = 10985) ->
    IdList = var:get_var(Role, day, ?var_day_red_point, []),
    sys_conn:pack_send(Code, {IdList}),
    ok;
push(_Role, Code) ->
    ?ERR("协议发送错误~w",[Code]),
    ok.

%% @doc 消除红点
-spec point(#role{}, pos_integer()) -> #role{}.
point(Role, Id) ->
    IdList = var:get_var(Role, day, ?var_day_red_point, []),
    DataIdList = red_point_data:get_all_red_point(),
    case lists:member(Id, DataIdList) of
        true ->
            case lists:member(Id, IdList) of
                true ->
                    Role;
                _ ->
                    NewRole = var:set_var(Role, day, ?var_day_red_point, [Id | IdList]),
                    NewRole
            end;
        _ ->
            Role
    end.

