%%----------------------------------------------------
%% 精英赛战斗宣言处理
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(arena_elite_manifesto).
-export([
    get_manifesto/1
    ,set_manifesto/2
    ,get_manifesto_id/2
]).
-include("common.hrl").
-include("role.hrl").
-include("arena_elite.hrl").

%% @doc 查看宣言信息
-spec get_manifesto(#role{}) -> list().
get_manifesto(#role{m_arena_elite = #m_arena_elite{extra = Extra}}) ->
    case lists:keyfind(?arena_elite_extra_data_manifsto2, 1, Extra) of
        {_, Manifestos} ->
            Manifestos;
        _ ->
            arena_elite_data:get_constant(default_declaration)
%%            arena_elite_data:init_manifesto()
    end.

%% @doc 设置宣言
-spec set_manifesto(#role{}, list()) -> list().
set_manifesto(Role = #role{m_arena_elite = MArenaElite = #m_arena_elite{extra = Extra}}, List) ->
    Manifestos = do_check(List, []),
    Role#role{m_arena_elite = MArenaElite#m_arena_elite{extra = lists:keystore(?arena_elite_extra_data_manifsto2, 1, Extra, {?arena_elite_extra_data_manifsto2, Manifestos})}}.
do_check([], L) -> L;
do_check([{Pos, Data}|List], L) ->
    case Pos >= 1 andalso Pos =<3 of
        true ->
            Id = util:if_true(is_integer(Data), Data, 0),
            do_check(List, [{Pos, Id}|L]);
        _ ->
            do_check(List, L)
    end.
%%do_check([], L) -> L;
%%do_check([{Pos, Msg} | List], L) when Pos =< 3 andalso Pos > 0 ->
%%    case lists:keyfind(Pos, 1, L) of
%%        false ->
%%            {NewMsg, _} = keyword:filter_return_keyword(Msg),
%%            do_check(List, [{Pos, NewMsg} | L]);
%%        _ ->
%%            ?ERR("设置精英赛宣言时参数错误:~w  当前宣言数据~w", [{Pos, Msg}, L]),
%%            do_check(List, L)
%%    end;
%%do_check([{_Pos, _Msg} | List], L) ->
%%    ?ERR("设置精英赛宣言时参数错误:~w", [{_Pos, _Msg}]),
%%    do_check(List, L).

%% 获取

%%%% @doc 随机一个宣言
%%-spec get_rand_manifesto(#role{} | list()) -> binary().
%%get_rand_manifesto([]) -> <<>>;
%%get_rand_manifesto(List) when is_list(List) ->
%%    RandList = [{Pos, arena_elite_data:get_rand_pro(Pos), Msg} || {Pos, Msg} <- List],
%%    case util:rand_list(RandList, 2) of
%%        {_, _, Msg} -> Msg;
%%        _ -> <<>>
%%    end;
%%get_rand_manifesto(Role) ->
%%    List = get_manifesto(Role),
%%    get_rand_manifesto(List).

%% @doc 随机一个宣言
-spec get_manifesto_id(#role{} | list(), pos_integer()) -> binary().
get_manifesto_id([], _Type) -> 0;
get_manifesto_id(List, Type) when is_list(List) ->
    case lists:keyfind(Type, 1, List) of
        {_, Id} when is_integer(Id) -> Id;
        _ ->
            InitManifesto = arena_elite_data:get_constant(default_declaration),
            list_util:keyfind(Type, InitManifesto, 0)
    end;
get_manifesto_id(Role, Type) ->
    List = get_manifesto(Role),
    get_manifesto_id(List, Type).