%%----------------------------------------------------
%%
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(test_rpc).
-export([handle/3]).

-include("common.hrl").
-include("tester.hrl").
-include("combat.hrl").
-include("guild.hrl").
-include("drama.hrl").
-include("arena.hrl").

handle(login, {Account, Now, Ticket}, _Tester) ->
    Args = [{<<"account">>, Account}, {<<"timestamp">>, ?i2b(Now)}, {<<"ticket">>, Ticket}, {<<"platform">>, <<"test">>}, {<<"idfa">>, <<"robot">>}],
    tester:pack_send(1110, {Args}),
    {ok};

handle(1110, {Code, Msg, RList, _LastCareer}, Tester) ->
    case RList of
        [R|_] ->
            ?DEBUG("准备登录~w ~ts ~ts", [element(1,R), element(2,R), element(3,R)]),
            tester:pack_send(10102, {element(1,R), element(2,R)}),
            {ok, Tester#tester{id = {element(1,R), element(2,R)}, name = element(3,R)}};
        [] when Code =:= 1 ->
            tester:pack_send(10101, {util:rand(0, 1), Tester#tester.name, util:rand_list([2,3,5]), <<"demo">>}),
            {ok};
        _L ->
            ?ERR("登录失败:~w ==>~w", [Msg, _L]),
            {stop}
    end;

handle(10101, {Code, _Msg, Rid, SrvId, _Name, _RegTime}, Tester = #tester{name = Name}) ->
    case Code of
        1 ->
            tester:pack_send(10102, {Rid, SrvId}),
            ?DEBUG("准备登录~w ~s ~s", [Rid, SrvId, Name]),
            {ok, Tester#tester{id = {Rid, SrvId}}};
        _ ->
            ?ERR("角色[~ts]创建账号失败:~s", [Name, _Msg]),
            {stop}
    end;

handle(10102, {Code, _Msg, _TmpId, _WorldLv}, Tester = #tester{name = Name}) ->
    case Code of
        1 ->
            tester:pack_send(10300, {}),
            ets:insert(tester_online, Tester),
            {ok, Tester#tester{is_login = ?true}};
        _ ->
            ?ERR("角色[~ts]登录失败:~w", [Name, _Msg]),
            {stop}
    end;

handle(10210, {MapId, _ResId, X, Y, Dir}, Tester) ->
    {ok, Tester#tester{map_id = MapId, x = X, y = Y, dir = Dir}};
handle(10215, {Rid, SrvId, Dir, X, Y}, Tester = #tester{id = {Rid, SrvId}}) ->
    {ok, Tester#tester{x = X, y = Y, dir = Dir}};

handle(10301, Data, Tester) ->
    NewTester = Tester#tester{
        lev = element(4, Data)
    },
    {ok, NewTester};

%% 命名
handle(10341, _Data, Tester) ->
    tester:pack_send(10342, {Tester#tester.account}),
    {ok};

handle(11000, _Data, _Tester) ->
    {ok};

handle(11101, {Bid}, _Tester) ->
    tester:pack_send(11102, {Bid}),
    #drama_data{act = Acts} = drama_data:get(Bid),
    [tester:pack_send(11100, {Bid,I}) || I <- lists:seq(1, length(Acts) + 2)],
    {ok};

handle(1199, {Time}, _Tester) ->
    put(heartbeat_time, Time),
    {ok};

handle(13302, Data, _Tester) ->
    case util:rand(1, 100) of
        1 -> tester:pack_send(13307, {element(1,Data),element(2,Data)});
        _ -> skip
    end,
    {ok};

handle(13304, Data, _Tester) ->
    tester:pack_send(13305, {element(1,Data),element(2,Data),util:rand_list([0,1,1,1])}),
    {ok};

handle(13320, {L}, Tester) ->
    [tester:pack_send(13303, {element(1,I),element(2,I)}) || I <- L],
    {ok, Tester};

handle(13501, {_Page, _Flag, _Num, _PageTotal, _N, L}, _Tester) ->
    case util:rand_list(L) of
        undefined -> skip;
        G ->
            %% tester:pack_send(13502, {element(1,G), element(2,G)}),
            tester:pack_send(13503, {element(1,G), element(2,G), util:rand_list([1,1,1,2])})
    end,
    {ok};

handle(13503, _Data, _Tester) ->
    %% ?ERR("====~w", [_Data]),
    {ok};

handle(13507, {_Page, _PageTotal, _Num, L}, _Tester) ->
    [tester:pack_send(13505, {util:rand_list([1,1,1,2]), element(1,I), element(2,I)}) || I <- L],
    {ok};

handle(13519, {L}, _Tester) ->
    I = util:rand_list(L),
    case util:rand(0, 5) of
        1 -> tester:pack_send(13513, {element(1,I),element(2,I)});
        2 -> tester:pack_send(13520, {element(1,I),element(2,I), util:rand(1,5)});
        _ -> skip
    end,
    {ok};

handle(20000, _, _Tester) ->
    put(in_combat, ?true),
    tester:pack_send(20026, {}),
    {ok};

handle(20002, _, _Tester) ->
    tester:pack_send(20019, {}),
    {ok};

handle(20004, _, _Tester) ->
    tester:pack_send(util:rand(500, 1500), 20005, {}),
    {ok};

handle(20006, _, _Tester) ->
    erase(in_combat),
    {ok};

handle(20008, _, _Tester) ->
    erase(in_combat),
    {ok};

handle(20027, _, _Tester) ->
    tester:pack_send(20001, {}),
    {ok};

%% 竞技场
handle(20201, {L, _Type}, #tester{}) ->
    case util:rand_list(L) of
        I when is_tuple(I) ->
            case util:rand(1, 3) of
                1 ->                        
                    Id = element(2, I),
                    SrvId = element(3, I),
                    tester:pack_send(20202, {Id, SrvId});
                2 ->                            % 查看敌方信息
                    Id = element(2, I),
                    SrvId = element(3, I),
                    tester:pack_send(20203, {Id, SrvId});
                _Err ->
                    skip
            end;
        _Err -> skip
    end,
    {ok};

handle(20417, Data, _Tester) ->
    Towers = element(8, Data),
    case get(partner_list) of
        PL = [_ | _] when Towers =/= [] ->
            Tower = util:rand_list(Towers),
            case util:rand(1,3) of
                1 ->
                    tester:pack_send(20402, {element(2,Tower), element(3,Tower), [{1,util:rand(1,3),element(1,util:rand_list(PL))}, {2, util:rand(1,3), element(1,util:rand_list(PL))}]});
                2 ->
                    tester:pack_send(20400, {element(2,Tower), element(3, Tower)});
                _ -> skip
            end;
        _ -> skip
    end,
    {ok};

handle(20432, {Logs = [_ | _]}, _Tester) ->
    case util:rand(1, 3) of
        1 -> tester:pack_send(20433, {element(1,util:rand_list(Logs))});
        _ -> skip
    end,
    {ok};

handle(24400, _Data, _Tester) ->
    tester:pack_send(24403, {1, [{1, 0, <<>>, 1}] ,1}),
    {ok};

handle(23900, _Data, #tester{id = {Id, SrvId}}) ->
    tester:pack_send(23901, {1, [{1, Id, SrvId, 1}] ,1}),
    {ok};

handle(_Cmd, _Data, _Tester) ->
    ?T_DBG("未处理协议号：~w", [_Cmd]),
    {ok}.
