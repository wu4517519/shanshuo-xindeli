%%----------------------------------------------------
%% @doc 检测
%% 
%% @author yqhuang(QQ:19123767)
%% @end
%%----------------------------------------------------
-module(merge_checker).

-export([
        check_all/0
    ]
).

-include("common.hrl").
-include("merge.hrl").

%%----------------------------------------------------
%% 检测全部
%%----------------------------------------------------
check_all() ->
    List = [target_db],
    case check_all(List) of
        ok -> ok;
        {false, Reason} -> {false, Reason}
    end.

check_all([]) -> ok;
check_all([H | T]) ->
    case check(H) of
        ok -> check_all(T);
        {false, Reason} -> {false, Reason}
    end.

check(target_db) ->
    Sql = "select count(*) from role",
    case merge_db:get_one(?merge_target, Sql) of
        {ok, undefined} -> ok;
        {ok, 0} -> ok;
        {ok, _R} ->
            ?INFO("==========~w", [_R]),
            {false, ?T("目标库非空库，请清档后继续")};
        {error, Reason}->
            {false, Reason};
        _ErrMsg -> {false, _ErrMsg}
    end.
