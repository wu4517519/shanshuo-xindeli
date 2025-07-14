%%%-------------------------------------------------------------------
%  家园版本转换
%% @author yzq<741287960@qq.com>
%%%-------------------------------------------------------------------
-module(home_ver).
-export([
         do/1
         ,do_home/1
         ]).

-include("common.hrl").
-include("home.hrl").

do({m_home, Ver = 1, Num, BuyNum, List, Programme, Soft, MaxSoft, LookId, LookList, LastVisitors, Worship, WorshipList,
    RandList, LastRandTime, SetList, LastHookTime, AccHookTime}
) ->
    AccHookItems = [],
    MHome = {m_home, Ver + 1, Num, BuyNum, List, Programme, Soft, MaxSoft, LookId, LookList, LastVisitors, Worship, WorshipList,
        RandList, LastRandTime, SetList, LastHookTime, AccHookTime, AccHookItems},
    do(MHome);
do({m_home, Ver = 2, Num, BuyNum, List, Programme, Soft, MaxSoft, LookId, LookList, LastVisitors, Worship, WorshipList,
    RandList, LastRandTime, SetList, LastHookTime, AccHookTime, AccHookItems}
) ->
    OpenFloor = util:if_true(LookId =/= 0 andalso List =/= [], [1], []),
    FloorList = [],
    MainFloor = util:if_true(LookId =/= 0 andalso List =/= [], 1, 0),
    MaxSumSoft = MaxSoft,
    MHome = {m_home, Ver + 1, Num, BuyNum, List, Programme, Soft, MaxSoft, LookId, LookList, LastVisitors, Worship, WorshipList,
        RandList, LastRandTime, SetList, LastHookTime, AccHookTime, AccHookItems, OpenFloor, FloorList, MainFloor, MaxSumSoft},
    do(MHome);
do(MHome = #m_home{ver = ?M_HOME_VER}) ->
    {ok, MHome};
do(MHome) ->
    ?ERR("未知的旧数据:~w", [MHome]),
    {false, ?T("家园数据转换失败")}.


do_home({home, Ver = 1, Id, Name, LookId, Bid, WallBid, LandBid, Soft, HomeUnit, OtherFloor, Log}) ->
    OpenFloor = [1],
    NowFloor = 1,
    Home = {home, Ver + 1, Id, Name, LookId, Bid, WallBid, LandBid, Soft, HomeUnit, OtherFloor, Log, OpenFloor, NowFloor},
    do_home(Home);
do_home(Home = #home{ver = ?HOME_VER}) ->
    {ok, Home}.
