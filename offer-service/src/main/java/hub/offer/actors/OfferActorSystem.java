package hub.offer.actors;

import akka.actor.typed.ActorSystem;
import akka.actor.typed.javadsl.AskPattern;
import hub.offer.model.OfferView;
import java.time.Duration;
import java.util.Optional;
import java.util.concurrent.ExecutionException;
import org.springframework.stereotype.Component;
import jakarta.annotation.PreDestroy;

/** Spring facade over the actor system. Actors refresh Redis on every update. */
@Component
public class OfferActorSystem {
    private static final Duration ASK_TIMEOUT = Duration.ofMillis(500);

    private final ActorSystem<OfferActors.Command> system;

    public OfferActorSystem(OfferCache cache) {
        this.system = ActorSystem.create(OfferActors.guardian(cache::put, cache::evict), "offers");
    }

    public void update(OfferView offer) {
        system.tell(new OfferActors.Update(offer));
    }

    public Optional<OfferView> lookup(long id) {
        return await(AskPattern.<OfferActors.Command, Optional<OfferView>>ask(
                system, replyTo -> new OfferActors.Lookup(id, replyTo), ASK_TIMEOUT, system.scheduler()), Optional.empty());
    }

    public boolean evict(long id) {
        return await(AskPattern.<OfferActors.Command, Boolean>ask(
                system, replyTo -> new OfferActors.Evict(id, replyTo), ASK_TIMEOUT, system.scheduler()), false);
    }

    private <T> T await(java.util.concurrent.CompletionStage<T> stage, T fallback) {
        try {
            return stage.toCompletableFuture().get();
        } catch (InterruptedException | ExecutionException e) {
            return fallback;
        }
    }

    @PreDestroy
    void shutdown() {
        system.terminate();
    }
}
