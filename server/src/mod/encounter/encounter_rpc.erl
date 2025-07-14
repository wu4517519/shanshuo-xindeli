%%----------------------------------------------------
%%  奇遇冒险
%%
%% @author linguohui
%%----------------------------------------------------
-module(encounter_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").

%%请求信息
handle(27100, {}, Role) ->
    encounter:push(Role),
    ok;

%%答题选项
handle(27101, {}, Role) ->
    role:send_buff_begin(),
    case encounter:answer(Role) of
        {ok, NewRole} ->
            role:send_buff_flush(),
            {reply, {?true, <<>>}, NewRole};
        {false, Reason} ->
            role:send_buff_clean(),
            {reply, {?false, Reason}};
        _ ->
            role:send_buff_clean(),
            {reply, {?false, ?T("答题失败")}}
    end;

%%请求拥有的全部图鉴
handle(27102, {}, Role) ->
    encounter:push(Role, 27102),
    ok;

%%奇遇翻页
handle(27103, {Id, Page}, Role) ->
    case encounter:page(Id, Page, Role) of
        {ok, NewRole} ->
            {ok, NewRole};
        _ ->
            ok
    end;

%%答题选项
handle(27104, {Choice}, Role) ->
    case encounter:choice(Choice, Role) of
        {ok, NewRole} ->
            {reply, {?true, <<>>}, NewRole};
        {false, Reason} ->
            {reply, {?false, Reason}};
        _ ->
            {reply, {?false, ?T("选择失败")}}
    end;

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.
