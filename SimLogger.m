classdef SimLogger < handle
    properties
        logData table;
        sim Sim;
        
        ongoingPairs = table( ...
            'Size', [0 5], ...
            'VariableTypes', ["int32", "int32", "int32", "int32", "double", "double", "logical"], ...
            'VariableNames', ["stepStart", "stepEnd", "w1ID", "w2ID", "angStart", "angEnd", "isStillTouching"]);
    end
    methods
        function obj = SimLogger(sim)
            error("not sure if I need it");
            obj.sim = sim;
            obj.logData = table();
        end
        function logStep(obj)
            obj.removeLargerThanPairsGroups();
            stepPairs = obj.getPairs();
            for p=stepPairs
                if obj.isNewPair(p)
                    obj.addPairToTemporaryTable(p);
                else
                    obj.updatePairEndStepAndAng(p);
                end
            end
            obj.moveNoTouchingPairsToLog();
        end
    end
    methods(Access=private)
        function stepPairs = getPairs(obj)
            
        end
    end
end